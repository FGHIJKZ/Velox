package com.velox.player.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object VeloxColors {
    val Background = Color(0xFF000000)
    val Surface = Color(0xFF0E1117)
    val Elevated = Color(0xFF171B24)
    val CardBorder = Color(0x22FFFFFF)
    val SkyAccent = Color(0xFF93C5FD)
    val SkyAccentDark = Color(0xFF1D4ED8)
    val OnSkyAccent = Color(0xFF081426)
    val Indigo = Color(0xFF6D72F5)
    val Foreground = Color(0xFFF8FAFC)
    val Muted = Color(0xFF94A3B8)
    val Emerald = Color(0xFF22C55E)
    val Amber = Color(0xFFF59E0B)
    val Destructive = Color(0xFFEF4444)
    val PillNavBg = Color(0xEA14171F)
}

private val VeloxDarkScheme = darkColorScheme(
    primary = VeloxColors.SkyAccent,
    onPrimary = VeloxColors.OnSkyAccent,
    primaryContainer = Color(0xFF1E3A5F),
    onPrimaryContainer = VeloxColors.SkyAccent,
    secondary = VeloxColors.Indigo,
    onSecondary = Color.White,
    background = VeloxColors.Background,
    onBackground = VeloxColors.Foreground,
    surface = VeloxColors.Surface,
    onSurface = VeloxColors.Foreground,
    surfaceVariant = VeloxColors.Elevated,
    onSurfaceVariant = VeloxColors.Muted,
    outline = VeloxColors.CardBorder,
    error = VeloxColors.Destructive,
)

@Composable
fun VeloxTheme(content: @Composable () -> Unit) {
    // Uses native Android system font (looped Thai on Android) matching Yamby 100%
    MaterialTheme(
        colorScheme = VeloxDarkScheme,
        content = content,
    )
}
