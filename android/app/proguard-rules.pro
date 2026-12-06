# WorkManager (tâche quotidienne) : R8 ne doit pas retirer le constructeur de la base Room, sinon l'application se ferme au lancement.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class * extends androidx.work.Worker
-keep class * extends androidx.work.ListenableWorker { <init>(android.content.Context, androidx.work.WorkerParameters); }

-dontwarn com.google.mlkit.vision.text.**
