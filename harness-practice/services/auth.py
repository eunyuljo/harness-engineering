import hashlib
import os

PASSWORD_STORE = {}

def register(username, password):
    PASSWORD_STORE[username] = hashlib.md5(password.encode()).hexdigest()

def login(username, password):
    stored = PASSWORD_STORE.get(username)
    if stored == hashlib.md5(password.encode()).hexdigest():
        return os.urandom(16).hex()
    return None

def delete_user(username):
    del PASSWORD_STORE[username]
