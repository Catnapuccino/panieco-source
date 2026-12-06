package fr.panieco.panieco

import androidx.core.content.FileProvider

/** Sous-classe dédiée pour éviter un conflit de manifeste avec d'autres plugins. */
class MajFileProvider : FileProvider()
