package com.velox.player.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SwitchColors
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object VeloxColors {
    val Background = Color(0xFF0A0D12)
    val OledBlack = Color(0xFF000000)
    val Surface = Color(0xFF12161E)
    val Elevated = Color(0xFF1A1F2A)
    val CardBorder = Color(0x22FFFFFF)
    val SkyAccent = Color(0xFF9CC7FF)
    val SkyAccentSoft = Color(0xFF23446D)
    val OnSkyAccent = Color(0xFF071B36)
    val Indigo = Color(0xFF6D72F5)
    val Foreground = Color(0xFFF5F7FA)
    val Muted = Color(0xFF94A0B4)
    val Emerald = Color(0xFF22C55E)
    val Amber = Color(0xFFF59E0B)
    val Destructive = Color(0xFFEF4444)
    val PillNavBg = Color(0xEA161B24)
}

@Composable
fun yambySwitchColors(): SwitchColors = SwitchDefaults.colors(
    checkedThumbColor = Color(0xFF082242),
    checkedTrackColor = VeloxColors.SkyAccent,
    checkedBorderColor = VeloxColors.SkyAccent,
    uncheckedThumbColor = Color(0xFF9EA6B6),
    uncheckedTrackColor = Color(0xFF1E232D),
    uncheckedBorderColor = Color(0xFF5D6677),
)

private val VeloxDarkScheme = darkColorScheme(
    primary = VeloxColors.SkyAccent,
    onPrimary = VeloxColors.OnSkyAccent,
    primaryContainer = VeloxColors.SkyAccentSoft,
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
    MaterialTheme(
        colorScheme = VeloxDarkScheme,
        content = content,
    )
}
