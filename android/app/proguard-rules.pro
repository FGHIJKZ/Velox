# Keep Flutter engine & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Velox native bridges & ExoPlayer PlatformView
-keep class com.velox.player.** { *; }

# Keep media_kit / libmpv JNI callbacks
-keep class com.alexmercerind.** { *; }
-keep class dev.jnis.** { *; }
-keep class ** implements com.sun.jna.** { *; }
-keepclassmembers class * extends com.sun.jna.** { *; }
-dontwarn com.sun.jna.**

# Keep AndroidX Media3 ExoPlayer
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**

# Keep sqflite & secure storage
-keep class com.tekartik.sqflite.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-dontwarn javax.annotation.**
-dontwarn org.bouncycastle.**
-dontwarn com.google.android.play.core.**
