from flask import Flask

app = Flask(__name__)


@app.get("/")
def index():
    return "<h1>Cloud Lab 13</h1>"
