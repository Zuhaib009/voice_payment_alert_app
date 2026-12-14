# Release builds are shrunk and obfuscated by R8. Keep this app's own native
# code as written: it is reached from the manifest, from Flutter platform
# channels and from the background services, and a renamed or removed class
# there crashes the app at startup.
-keep class com.xhbtech.paymentalerts.** { *; }

# Flutter embedding and plugin registration (looked up by name).
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Google Mobile Ads / User Messaging Platform (they ship their own rules;
# these only silence warnings about optional classes).
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.ump.**

# WorkManager (used by Google Mobile Ads) starts at app launch through
# androidx.startup and opens its Room database. Room finds the generated
# WorkDatabase_Impl by name; if R8 renames or removes it the app crashes
# immediately: "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class androidx.work.** { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.room.** { *; }
-keep class androidx.startup.** { *; }
-keep class * implements androidx.startup.Initializer { *; }
-dontwarn androidx.work.**
-dontwarn androidx.room.**

# Flutter references Play Core (deferred components) only when used.
-dontwarn com.google.android.play.core.**

# Keep line numbers so crash logs point at the right place.
-keepattributes SourceFile,LineNumberTable
