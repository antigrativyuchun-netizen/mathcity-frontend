# ProGuard rules for MathCity AI release builds.
# Unused Google ML Kit OCR rules were removed alongside google_mlkit_text_recognition
# to eliminate MlKitInitProvider and datatransport telemetry at startup.

# Keep on-device Apache 2.0 Tesseract4Android JNI bindings (zero telemetry).
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }

# Keep Google Sign-In plugin and Play Services Auth classes in release AAB/APK builds.
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class com.google.android.gms.auth.api.signin.** { *; }
