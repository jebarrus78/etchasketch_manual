from turtle import Turtle, Screen

tim = Turtle()
screen = Screen()
tim.shape("turtle")


def move_forward():
    tim.forward(10)
def move_backward():
    tim.backward(10)
def turn_left():
    tim.left(10)
def turn_right():
    tim.right(10)
def clear():
    tim.clear()
def home():
    tim.home()
def reset():
    tim.reset()

screen.listen()
screen.onkey(key="w", fun=move_forward)
screen.onkey(key="s", fun=move_backward)
screen.onkey(key="a", fun=turn_left)
screen.onkey(key="d", fun=turn_right)
screen.onkey(key="c", fun=clear)
screen.onkey(key="h", fun=home)
screen.onkey(key="r", fun=reset)


screen.exitonclick()
