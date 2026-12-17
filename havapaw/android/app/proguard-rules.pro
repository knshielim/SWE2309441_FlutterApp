# TensorFlow Lite: the optional GPU delegate is not used by the app
-dontwarn org.tensorflow.lite.gpu.**
-dontwarn org.tensorflow.lite.gpu.GpuDelegateFactory$Options
# Keep TensorFlow Lite classes used through JNI
-keep class org.tensorflow.lite.** { *; }
# flutter_local_notifications: scheduled medication reminders are saved with Gson
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
