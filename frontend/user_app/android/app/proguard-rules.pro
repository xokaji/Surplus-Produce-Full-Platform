# PayHere Android Mobile SDK ProGuard / R8 Keep Rules
-keepattributes Signature
-keepattributes *Annotation*

-keep interface retrofit2.** { *; }
-keep class retrofit2.** { *; }
-keep class okhttp3.** { *; }
-keep class okio.** { *; }

-keep class lk.payhere.** { *; }
-keep class lk.payhere.androidsdk.** { *; }
-keep interface lk.payhere.androidsdk.** { *; }
-keep interface u2.c { *; }
