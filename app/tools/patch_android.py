#!/usr/bin/env python3
"""Ajoute au AndroidManifest.xml les permissions Bluetooth/Internet et le nom GreenGlass.
Usage : python3 tools/patch_android.py android/app/src/main/AndroidManifest.xml"""
import re, sys

path = sys.argv[1] if len(sys.argv) > 1 else "android/app/src/main/AndroidManifest.xml"
s = open(path, encoding="utf-8").read()

if "BLUETOOTH_SCAN" in s:
    print("Manifest déjà modifié.")
    sys.exit(0)

block = """
    <uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-feature android:name="android.hardware.bluetooth_le" android:required="false" />
"""
s, n = re.subn(r"(<manifest[^>]*>)", lambda m: m.group(1) + block, s, count=1)
if n != 1:
    sys.exit("Balise <manifest> introuvable.")
s = re.sub(r'android:label="[^"]*"', 'android:label="GreenGlass"', s, count=1)
# le namespace tools n'est pas nécessaire ; usesPermissionFlags est un attribut android:
open(path, "w", encoding="utf-8").write(s)
print("Manifest modifié :", path)
