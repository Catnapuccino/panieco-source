package fr.panieco.panieco

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

// Widget de l'écran d'accueil : ce qu'il reste à acheter. L'app écrit le texte, le widget l'affiche ; toucher ouvre Panieco.
class ListeWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, vue(context))
    }

    companion object {
        fun vue(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences("panieco_widget", Context.MODE_PRIVATE)
            val lignes = prefs.getString("lignes", "") ?: ""
            val total = prefs.getInt("total", 0)
            val v = RemoteViews(context.packageName, R.layout.widget_liste)
            v.setTextViewText(R.id.widget_titre, if (total == 0) "Liste · rien à acheter" else "Liste · $total à acheter")
            v.setTextViewText(R.id.widget_texte, if (lignes.isEmpty()) "Ouvrez Panieco pour ajouter des articles." else lignes)
            val ouvrir = PendingIntent.getActivity(context, 1, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            v.setOnClickPendingIntent(R.id.widget_racine, ouvrir)
            return v
        }

        fun rafraichir(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, ListeWidget::class.java))
            for (id in ids) m.updateAppWidget(id, vue(context))
        }
    }
}
