# Keep WebRTC native/JNI classes
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**
-keep class com.cloudwebrtc.webrtc.** { *; }

# Keep Flutter embedding & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep MapLibre GL JNI bridges
-keep class org.maplibre.** { *; }
-dontwarn org.maplibre.**

# Keep flutter_local_notifications & Gson/reflection receivers
-keep class com.dexterous.** { *; }
-keep class app.alongside.mobile.CheckInAlarmReceiver { *; }
-keep class app.alongside.mobile.RideForegroundService { *; }

# Keep Firebase / GMS safe under R8
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
