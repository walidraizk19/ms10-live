# Building MS10 Live for Android

Everything here was learned the hard way on a 2 GB build box. If you follow it
you get a signed, installable release APK without rediscovering any of it.

The Flutter app lives in this repo. The Node server is a separate repo
(`ms10-live-server`) and is built by Render, not here.

## Toolchain that works

- Flutter 3.50.1 stable (ships Dart 3.14.0)
- JDK 21 (Temurin 21.0.13.1+2). Newer JDKs are untested on this project.
- Android SDK with:
  - platforms: android-36 (34 and 35 also installed, 36 is the compile/target SDK)
  - build-tools 36.0.0
  - NDK 28.2.13676358
  - CMake 3.22.1 (required by the `jni` plugin; without it the build fails)
- minSdk 24, targetSdk 36

On the box this was set up on, the toolchain sits outside the project:

```
/tmp/flutter                       # Flutter 3.50.1
/tmp/sdk/jdk-21.0.13.1+2           # JDK 21
/tmp/android-sdk                   # SDK root
```

## Environment for a build

```bash
export ANDROID_SDK_ROOT=/tmp/android-sdk
export ANDROID_HOME=/tmp/android-sdk
export PATH="/tmp/android-sdk/cmake/3.22.1/bin:/tmp/flutter/bin:/tmp/sdk/jdk-21.0.13.1+2/bin:$PATH"
```

CMake must be on `PATH`, not just installed. The `jni` plugin looks for `ninja`
inside the CMake directory, and a bare `cmake` elsewhere on the box is not enough.

## Release APK (arm64 only)

```bash
MS10_ABI=arm64-v8a flutter build apk --release --target-platform android-arm64
```

Output: `build/app/outputs/flutter-apk/app-release.apk`.

`MS10_ABI` is read by `android/app/build.gradle.kts` in two places: it sets
`ndk.abiFilters` and it excludes the other ABIs' native libraries from packaging.
Both are needed. Without the packaging excludes the APK still advertises every
ABI, and a 32-bit phone installs it and crashes on launch because the Flutter
engine inside is arm64 only.

A universal (all-ABI) APK cannot be built on a 2 GB box. Gradle gets OOM-killed
while merging native libraries. If you ever need 32-bit support, build it on a
machine with at least 4 GB and drop `MS10_ABI`.

Expect roughly 60 to 100 seconds for a warm build. If a build fails once with a
Gradle error and no compiler error above it, re-run the identical command once
before investigating: on this box that failure is usually the OOM killer, not the
code. Check the artifact afterwards (`aapt2 dump badging`) rather than assuming.

## Gradle memory tuning

`android/gradle.properties` is tuned for a 2 GB box. Do not "clean it up":

```
org.gradle.jvmargs=-Xmx512m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=128m -XX:+UseSerialGC
org.gradle.workers.max=1
org.gradle.vfs.watch=false
kotlin.daemon.jvmargs=-Xmx192m -XX:MaxMetaspaceSize=96m
android.useAndroidX=true
android.newDsl=false
android.builtInKotlin=false
kotlin.compiler.execution.strategy=in-process
kotlin.incremental=false
org.gradle.parallel=false
org.gradle.daemon=false
android.enableAapt2daemon=false
```

Why each one matters:

- `-Xmx512m` with `-XX:MaxMetaspaceSize=512m`: a bigger heap is not better here.
  With 768m the Gradle JVM plus a second Kotlin JVM came to roughly 900 MB each
  and the box killed one of them mid-build, which shows up as
  "Gradle build daemon disappeared unexpectedly" with no compiler error. The
  metaspace has to stay roomy because R8 and Kotlin both load a lot of classes,
  and a small metaspace fails differently (inside the JVM, not with a kill).
- `kotlin.incremental=false`: this is the setting that actually keeps Kotlin
  compiling inside the Gradle process. `kotlin.compiler.execution.strategy=in-process`
  on its own still let a separate Kotlin daemon start.
- `org.gradle.daemon=false` and `org.gradle.parallel=false`: no idle JVM and no
  second worker competing for the same memory.
- `android.enableAapt2daemon=false`: one fewer process.
- `android.newDsl=false` and `android.builtInKotlin=false`: this project uses the
  classic Kotlin Gradle plugin setup; the new defaults break the plugins here.

R8 is off in `android/app/build.gradle.kts` (`isMinifyEnabled = false`,
`isShrinkResources = false`) for the same reason: it is the biggest memory peak in
a release build, and the APK is only a little larger without it. Updates keep
working because the signing key is unchanged.

With a warm Gradle cache a release build takes about two minutes on that box. A
cold one downloads SDK platforms and dependencies first and is much more likely
to be killed, so prefer a box that has built once already.

## Signing

`android/app/build.gradle.kts` reads `android/key.properties` when that file
exists:

```
storeFile=...        # path to the .jks
storePassword=...
keyAlias=...
keyPassword=...
```

`key.properties` and the keystore are **never committed to this repo**. They live
in the private repo `walidraizk19/ms10-live-keys` (keystore, key.properties and a
README), and the passwords are also in the password vault under the entry named
"MS10 Live release keystore". Read them from there; do not paste them into a
build log, a commit, or a chat.

The released APKs are signed with certificate SHA-256:

```
05e319e640c80b640f12f43762a721340f7b3405a83f2e8bdbe1c31d7e1eaf97
```

The original 1.4.5 keystore was lost, so this is a replacement key. Anyone still
on an install signed with the old key has to uninstall and reinstall once. Do not
change the key again without telling the users, because the same rule applies
every time.

## Version bump before every build

`pubspec.yaml`:

```
version: 1.4.10+15
```

That is `versionName+versionCode`. Bump both for every APK you hand over, or the
installer will refuse the update and the update prompt will misfire. The app
compares its own `versionCode` against `/api/manifest` on the server.

## Publishing a release

- Always publish as a **pre-release**. `releases/latest` is what installed apps
  read for the update prompt; keeping it on the last known-good build is what
  stops a broken update from reaching everyone.
- Upload the APK twice, same bytes: `ms10-live-<version>.apk` and `ms10-live.apk`
  (the stable name for a plain download link).
- Verify from outside with no token: the release page returns 200, both assets
  are listed, `releases/latest` still points at the old version, and an anonymous
  download's sha256 matches the build you made.

## Web build (used for screenshots and the site)

```bash
flutter build web --release
python3 -m http.server 8123 --bind 127.0.0.1 --directory build/web
google-chrome --headless=new --no-sandbox --disable-gpu --enable-unsafe-swiftshader \
  --window-size=430,932 --virtual-time-budget=22000 \
  --screenshot=/tmp/shot.png "http://127.0.0.1:8123/?demo=home"
```

QA-only URL switches, useful for screenshots without a device:

- `?demo=home` skips onboarding
- `?demo=club` opens a club page (`&egypt=1&name=الأهلي` for an Egyptian club)
- `?section=0|1|2` opens the live, today or finished home section
- `?tab=0..3` picks a bottom tab

The site itself is the same Dart code compiled to web, served by the server repo.

## Server deploys

Render auto-deploy is **off** for `ms10-live-server` (service
`srv-dc7vpil9el5s739d0f60`). Pushing to main changes nothing live. After a push,
open the Render dashboard, then Manual Deploy, then Deploy latest commit, and
check the deploy shows "Deploy succeeded / Live" with the right commit hash.

If you change the shape of a cached response, bump the cache key in `server.js`
(`squad3:` style). Otherwise the old body keeps being served for the rest of its
TTL and your fix looks like it did nothing.
