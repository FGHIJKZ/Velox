package com.velox.player.ui.theme

import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SwitchColors
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import com.velox.player.data.model.AppSettings

object VeloxColors {
    val Background = Color(0xFF111318)
    val OledBlack = Color(0xFF000000)
    val Surface = Color(0xFF171A20)
    val Elevated = Color(0xFF1E222A)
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
    val PillNavBg = Color(0xF01C2027)
}

val LocalVeloxAccent = staticCompositionLocalOf { VeloxColors.SkyAccent }
val LocalVeloxLoadingStyle = staticCompositionLocalOf { "dots" }
val LocalVeloxListAnim = staticCompositionLocalOf { true }
val LocalVeloxIsDark = staticCompositionLocalOf { true }

fun themeAccentColor(themeId: String): Color = when (themeId) {
    "indigo" -> Color(0xFF818CF8)
    "emerald" -> Color(0xFF34D399)
    "rose" -> Color(0xFFFB7185)
    "amber" -> Color(0xFFFBBF24)
    "violet" -> Color(0xFFC084FC)
    else -> Color(0xFF9CC7FF)
}

@Composable
fun yambySwitchColors(): SwitchColors {
    val accent = LocalVeloxAccent.current
    return SwitchDefaults.colors(
        checkedThumbColor = Color(0xFF082242),
        checkedTrackColor = accent,
        checkedBorderColor = accent,
        uncheckedThumbColor = Color(0xFF9EA6B6),
        uncheckedTrackColor = Color(0xFF1E232D),
        uncheckedBorderColor = Color(0xFF5D6677),
    )
}

@Composable
fun VeloxTheme(
    settings: AppSettings = AppSettings(),
    content: @Composable () -> Unit,
) {
    val systemDark = isSystemInDarkTheme()
    val darkTheme = when (settings.themeModeNight) {
        "light" -> false
        "system" -> systemDark
        else -> true
    }
    val context = LocalContext.current
    val baseAccent = themeAccentColor(settings.themeId)

    val scheme = if (settings.isDynamicTheme && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
    } else if (darkTheme) {
        darkColorScheme(
            primary = baseAccent,
            onPrimary = Color(0xFF071B36),
            primaryContainer = baseAccent.copy(alpha = 0.22f),
            onPrimaryContainer = baseAccent,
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
    } else {
        lightColorScheme(
            primary = baseAccent,
            onPrimary = Color(0xFF0A1628),
            primaryContainer = baseAccent.copy(alpha = 0.18f),
            onPrimaryContainer = Color(0xFF0A1628),
            secondary = VeloxColors.Indigo,
            onSecondary = Color.White,
            background = Color(0xFFF3F5F8),
            onBackground = Color(0xFF111827),
            surface = Color.White,
            onSurface = Color(0xFF111827),
            surfaceVariant = Color(0xFFE8ECF2),
            onSurfaceVariant = Color(0xFF4B5563),
            outline = Color(0x22000000),
            error = VeloxColors.Destructive,
        )
    }

    val effectiveAccent = if (settings.isDynamicTheme && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        scheme.primary
    } else {
        baseAccent
    }

    CompositionLocalProvider(
        LocalVeloxAccent provides effectiveAccent,
        LocalVeloxLoadingStyle provides settings.loadingStyle,
        LocalVeloxListAnim provides settings.listAnimation,
        LocalVeloxIsDark provides darkTheme,
    ) {
        MaterialTheme(
            colorScheme = scheme,
            content = content,
        )
    }
}
