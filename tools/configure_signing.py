#!/usr/bin/env python3
"""يفعّل توقيع الإصدار الثابت في android/app/build.gradle.kts.

إن لم تتوفر أسرار التوقيع (KEYSTORE_BASE64 ...) يترك التوقيع الافتراضي (debug)
ويطبع تحذيراً واضحاً بدل أن يفشل البناء.
"""
import base64
import os
import re
import sys

GRADLE = "android/app/build.gradle.kts"
KEYSTORE = "android/app/release.jks"

b64 = os.environ.get("KEYSTORE_BASE64", "").strip()
if not b64:
    # ALLOW_DEBUG_SIGNING=false (الافتراضي في main.yml الجديد) يوقف البناء بدل التوقيع بمفتاح debug بصمت.
    # أي قيمة أخرى/غير موجودة = السلوك القديم (تحذير فقط) للتوافق مع النسخ القديمة من الـ workflow.
    if os.environ.get("ALLOW_DEBUG_SIGNING", "true").strip().lower() == "false":
        print("::error::KEYSTORE_BASE64 غير موجود. أضف أسرار التوقيع الأربعة، أو شغّل البناء مع تفعيل allow_debug_signing.")
        sys.exit(1)
    print("::warning::KEYSTORE_BASE64 غير موجود: سيُوقَّع التطبيق بمفتاح debug، ولن يتحدّث فوق النسخة المثبتة.")
    sys.exit(0)

for name in ("KEYSTORE_PASSWORD", "KEY_PASSWORD", "KEY_ALIAS"):
    if not os.environ.get(name, "").strip():
        print(f"::error::السر {name} غير موجود.")
        sys.exit(1)

with open(KEYSTORE, "wb") as f:
    f.write(base64.b64decode(b64))

src = open(GRADLE, encoding="utf-8").read()
if 'create("release")' in src:
    print("التوقيع مضبوط بالفعل.")
    sys.exit(0)

block = '''
    signingConfigs {
        create("release") {
            storeFile = file("release.jks")
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
        }
    }
'''
new, n = re.subn(r"^android\s*\{\s*\n", lambda m: m.group(0) + block, src, count=1, flags=re.M)
if n != 1:
    print("::error::لم أجد كتلة android { في build.gradle.kts")
    sys.exit(1)

new, n2 = re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                  'signingConfig = signingConfigs.getByName("release")', new)
if n2 < 1:
    print("::error::لم أجد signingConfig الخاص بـ debug لاستبداله.")
    sys.exit(1)

open(GRADLE, "w", encoding="utf-8").write(new)
print("تم تفعيل توقيع الإصدار الثابت.")
