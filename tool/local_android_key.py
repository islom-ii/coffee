"""Create a private signing identity, reusable for offline APK updates."""
import os
from pathlib import Path
import secrets
import subprocess

android = Path(__file__).resolve().parents[1] / "android"
config = android / "local-signing.properties"
store = android / "foodpoint-local.jks"
os.umask(0o077)
if config.exists() and store.exists():
    print("Using existing local signing identity")
elif config.exists() or store.exists():
    raise SystemExit("Incomplete signing identity. Restore the missing file from your backup.")
else:
    password = secrets.token_urlsafe(32)
    subprocess.run(
        ["keytool", "-genkeypair", "-alias", "foodpoint-local",
         "-keystore", str(store), "-storetype", "PKCS12",
         "-storepass:env", "FP_STOREPASS", "-keyalg", "RSA", "-keysize", "3072",
         "-validity", "10000", "-dname", "CN=FoodPoint Local"],
        env={**os.environ, "FP_STOREPASS": password}, check=True,
    )
    with config.open("x", encoding="utf-8") as out:
        out.write(f"storeFile={store.name}\nkeyAlias=foodpoint-local\n"
                  f"storePassword={password}\nkeyPassword={password}\n")
    print("Created local signing identity. Keep both files private for future updates.")
