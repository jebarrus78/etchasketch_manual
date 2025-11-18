<#
Upload-to-GitHub PowerShell helper
Usage (from project root):
  .\upload_to_github.ps1 -RemoteUrl "https://github.com/USER/REPO.git" [-Branch main] [-CommitMessage "msg"]

What it does:
 - checks that git is available
 - initializes a git repo if none exists
 - ensures branch (default: main)
 - stages all files and commits (if there are changes)
 - adds/updates remote `origin`
 - fetches remote, attempts a safe rebase of origin/main
 - pushes local branch to origin and sets upstream

Notes:
 - This script does NOT embed credentials. Use SSH or Git Credential Manager / PAT for HTTPS.
 - It will abort if merge conflicts appear during pull - resolve manually.
#>

param(
    [string]$RepoPath = (Get-Location).Path,
    [Parameter(Mandatory=$true)][string]$RemoteUrl,
    [string]$Branch = "main",
    [string]$CommitMessage = "Initial import from local project"
)

function Fail([string]$msg) {
    Write-Error $msg
    exit 1
}

Write-Host "Starting upload helper in: $RepoPath"

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Fail "git is not installed or not on PATH. Install Git for Windows and retry: https://git-scm.com/download/win"
}

Push-Location -Path $RepoPath
try {
    $inside = & git rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -ne 0 -or $inside -ne 'true') {
        Write-Host "No git repository found. Initializing..."
        & git init
        if ($LASTEXITCODE -ne 0) { Fail "git init failed" }
    } else {
        Write-Host "Repository already initialized."
    }

    # ensure branch
    $current = (& git rev-parse --abbrev-ref HEAD) -replace "`r|`n", ''
    if ($current -ne $Branch) {
        # If branch exists locally, checkout it; else create from current
        $branchExists = $false
        & git show-ref --verify --quiet "refs/heads/$Branch" 2>$null
        if ($LASTEXITCODE -eq 0) { $branchExists = $true }

        if ($branchExists) {
            Write-Host "Checking out existing branch $Branch"
            & git checkout $Branch
            if ($LASTEXITCODE -ne 0) { Fail "git checkout $Branch failed" }
        } else {
            Write-Host "Creating and switching to branch $Branch"
            & git checkout -b $Branch
            if ($LASTEXITCODE -ne 0) { Fail "git checkout -b $Branch failed" }
        }
    } else {
        Write-Host "On branch $Branch"
    }

    # Stage and commit
    Write-Host "Staging files..."
    & git add .
    if ($LASTEXITCODE -ne 0) { Fail "git add failed" }

    $status = & git status --porcelain
    if ([string]::IsNullOrWhiteSpace($status)) {
        Write-Host "Nothing to commit."
    } else {
        Write-Host "Committing changes..."
        & git commit -m $CommitMessage
        if ($LASTEXITCODE -ne 0) { Write-Warning "Commit command returned non-zero; perhaps no changes to commit" }
    }

    # Setup remote
    $remoteUrlCurrent = (& git remote get-url origin 2>$null) -join ""
    if ($LASTEXITCODE -eq 0 -and $remoteUrlCurrent) {
        if ($remoteUrlCurrent -ne $RemoteUrl) {
            Write-Host "Remote 'origin' exists and differs. Updating URL to $RemoteUrl"
            & git remote set-url origin $RemoteUrl
            if ($LASTEXITCODE -ne 0) { Fail "git remote set-url failed" }
        } else {
            Write-Host "Remote 'origin' already set to target URL"
        }
    } else {
        Write-Host "Adding remote 'origin' -> $RemoteUrl"
        & git remote add origin $RemoteUrl
        if ($LASTEXITCODE -ne 0) { Fail "git remote add failed" }
    }

    Write-Host "Fetching from origin..."
    & git fetch origin
    if ($LASTEXITCODE -ne 0) { Write-Warning "git fetch returned non-zero (may be empty remote or auth required)" }

    # If remote has the branch, try to rebase safely
    $ls = & git ls-remote --heads origin $Branch 2>$null
    $remoteHasBranch = -not [string]::IsNullOrWhiteSpace($ls)
    if ($remoteHasBranch) {
        Write-Host "Remote has branch $Branch. Attempting safe pull --rebase. If conflicts occur, script will stop for manual resolution."
        $pullResult = & git pull --rebase origin $Branch 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Pull failed or conflicts detected:\n$pullResult"
            Fail "Resolve conflicts manually and re-run the script."
        } else {
            Write-Host "Pulled and rebased successfully."
        }
    } else {
        Write-Host "Remote does not have branch $Branch (or could not detect). Will push as new branch."
    }

    Write-Host "Pushing to origin/$Branch..."
    $push = & git push -u origin $Branch 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Push failed:\n$push"
        Fail "Push failed. Check auth, permissions, and whether remote changed."
    }

    Write-Host "Push successful. Done."
} finally {
    Pop-Location
}
