import firebase_admin
from firebase_admin import credentials, auth

cred = credentials.Certificate("firebase_key.json")
firebase_admin.initialize_app(cred)

uid = "YoL0sGBImnZ94qRUuSuwkrtYbAe2"

custom_token = auth.create_custom_token(uid)
print(custom_token.decode())
