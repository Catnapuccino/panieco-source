package fr.panieco.panieco

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

// Tâche quotidienne : démarre Flutter sans écran, exécute `tacheFond` (lib/tache_fond.dart), attend qu'elle ait fini.
class TacheFond(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {
    override fun doWork(): Result {
        val fini = CountDownLatch(1)
        val main = Handler(Looper.getMainLooper())
        var moteur: FlutterEngine? = null
        main.post {
            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(applicationContext)
                loader.ensureInitializationComplete(applicationContext, null)
                val e = FlutterEngine(applicationContext)
                moteur = e
                GeneratedPluginRegistrant.registerWith(e)
                MethodChannel(e.dartExecutor.binaryMessenger, "fr.panieco/fond").setMethodCallHandler { call, result ->
                    when (call.method) {
                        "notifier" -> result.success(Notifs.envoyer(applicationContext, call.argument<String>("titre") ?: "", call.argument<String>("texte") ?: ""))
                        "fini" -> { result.success(true); fini.countDown() }
                        else -> result.notImplemented()
                    }
                }
                e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "package:panieco/tache_fond.dart", "tacheFond"))
            } catch (ex: Exception) {
                fini.countDown()
            }
        }
        fini.await(4, TimeUnit.MINUTES)
        main.post { moteur?.destroy() }
        return Result.success()
    }

    companion object {
        fun planifier(ctx: Context, activer: Boolean) {
            val wm = WorkManager.getInstance(ctx)
            if (!activer) {
                wm.cancelUniqueWork("panieco-quotidien")
                return
            }
            val req = PeriodicWorkRequest.Builder(TacheFond::class.java, 6, TimeUnit.HOURS, 2, TimeUnit.HOURS)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build()
            wm.enqueueUniquePeriodicWork("panieco-quotidien", ExistingPeriodicWorkPolicy.UPDATE, req)
        }
    }
}
