# Preserve flutter_local_notifications models, receivers & Gson generic TypeToken metadata under R8 minification
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers class * extends com.google.gson.reflect.TypeToken { *; }
-dontwarn com.google.errorprone.annotations.**
