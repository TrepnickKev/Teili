# Keep rules for plugins that use reflection or native callbacks. Without
# these, R8 strips classes that are referenced only from JNI or reflection,
# and the release build crashes when the path is exercised.

# flutter_secure_storage: EncryptedSharedPreferences + Tink ciphers loaded
# reflectively at runtime. Holds the identity key.
-keep class androidx.security.crypto.** { *; }
-keep class com.google.crypto.tink.** { *; }

# flutter_local_notifications: GSON (de)serialises notification models
# reflectively; keep them and the plugin classes.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# workmanager: the background Dart callback dispatcher is invoked via the
# WorkManager Worker; keep the plugin + androidx.work classes.
-keep class dev.fluttercommunity.workmanager.** { *; }
-keep class androidx.work.** { *; }

# bonsoir: mDNS discovery callbacks from Android's NsdManager.
-keep class fr.skyost.bonsoir.** { *; }

# Generic safety net: Flutter plugins commonly enumerate enum values via
# reflection across the JNI boundary.
-keepclassmembers enum * { *; }
