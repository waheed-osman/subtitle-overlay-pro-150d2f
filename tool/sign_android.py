import os

KS = "tool/factory.keystore"
if not os.path.exists(KS):
    raise SystemExit("no keystore: skipping fixed signing")
KTS = """
android {
    signingConfigs {
        create("factory") {
            storeFile = file("../../tool/factory.keystore")
            storePassword = "factory123"
            keyAlias = "factory"
            keyPassword = "factory123"
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("factory")
        }
    }
}
"""
GROOVY = """
android {
    signingConfigs {
        factory {
            storeFile file("../../tool/factory.keystore")
            storePassword "factory123"
            keyAlias "factory"
            keyPassword "factory123"
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.factory
        }
    }
}
"""
for name, block in (("android/app/build.gradle.kts", KTS), ("android/app/build.gradle", GROOVY)):
    if not os.path.exists(name):
        continue
    g = open(name, encoding="utf-8").read()
    if "factory.keystore" not in g:
        open(name, "w", encoding="utf-8").write(g + block)
        print("fixed signing key applied to", name)
    break
