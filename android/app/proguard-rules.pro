# Keep reflection-based plugin entry points. Flutter ships consumer rules for
# the engine, but these plugins use Gson, platform callbacks or class names.
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }
-keep class com.baseflow.geolocator.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }
-keep class com.lyokone.location.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn org.joda.time.**
