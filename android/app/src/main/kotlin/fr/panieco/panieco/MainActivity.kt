package fr.panieco.panieco

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var dictee: MethodChannel.Result? = null

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 77) {
            val r = dictee
            dictee = null
            val liste = if (resultCode == RESULT_OK) data?.getStringArrayListExtra(android.speech.RecognizerIntent.EXTRA_RESULTS) else null
            r?.success(liste?.firstOrNull())
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.panieco/natif").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "notifier" -> result.success(notifier(call.argument<String>("titre") ?: "", call.argument<String>("texte") ?: ""))
                    "dicter" -> {
                        if (dictee != null) { result.success(null); return@setMethodCallHandler }
                        dictee = result
                        val i = Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                            .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL, android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE, "fr-FR")
                            .putExtra(android.speech.RecognizerIntent.EXTRA_PROMPT, "Dites vos produits, par exemple : lait, pain et œufs")
                        try {
                            startActivityForResult(i, 77)
                        } catch (e: Exception) {
                            dictee = null
                            result.success(null)
                        }
                    }
                    "planifier" -> {
                        TacheFond.planifier(this, call.argument<Boolean>("activer") ?: true)
                        result.success(true)
                    }
                    "widget" -> {
                        getSharedPreferences("panieco_widget", MODE_PRIVATE).edit()
                            .putString("lignes", call.argument<String>("lignes") ?: "")
                            .putInt("total", call.argument<Int>("total") ?: 0).apply()
                        ListeWidget.rafraichir(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("natif", e.message, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.panieco/installer").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "peutInstaller" -> result.success(packageManager.canRequestPackageInstalls())
                    "autoriser" -> {
                        val i = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                        startActivity(i)
                        result.success(true)
                    }
                    "verifierSignature" -> result.success(memeSignature(call.argument<String>("chemin")!!))
                    "installer" -> {
                        val f = File(call.argument<String>("chemin")!!)
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", f)
                        val i = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("maj", e.message, null)
            }
        }
    }

    // Empreintes des certificats de signature d'un paquet : celui de l'APK téléchargé doit correspondre à celui de l'app installée.
    @Suppress("DEPRECATION")
    private fun empreintes(info: android.content.pm.PackageInfo?): Set<String> {
        if (info == null) return emptySet()
        val liste = ArrayList<android.content.pm.Signature>()
        if (Build.VERSION.SDK_INT >= 28) {
            val si = info.signingInfo
            if (si != null) {
                val src = if (si.hasMultipleSigners()) si.apkContentsSigners else si.signingCertificateHistory
                if (src != null) liste.addAll(src)
            }
        } else {
            val src = info.signatures
            if (src != null) liste.addAll(src)
        }
        val md = MessageDigest.getInstance("SHA-256")
        val res = HashSet<String>()
        for (sig in liste) {
            res.add(md.digest(sig.toByteArray()).joinToString("") { b -> "%02x".format(b) })
        }
        return res
    }

    @Suppress("DEPRECATION")
    private fun memeSignature(chemin: String): Boolean {
        val pm = packageManager
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val apk = pm.getPackageArchiveInfo(chemin, flags) ?: return false
        if (apk.packageName != packageName) return false
        val moi = pm.getPackageInfo(packageName, flags)
        val a = empreintes(apk)
        return a.isNotEmpty() && a.intersect(empreintes(moi)).isNotEmpty()
    }

    // Notification simple (baisse de prix). Android 13+ : l'autorisation est demandée la première fois.
    private fun notifier(titre: String, texte: String): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
            return false
        }
        return Notifs.envoyer(this, titre, texte)
    }
}
