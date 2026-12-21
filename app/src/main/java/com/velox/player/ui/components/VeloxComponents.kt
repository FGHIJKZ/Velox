package com.velox.player.ui.components

import android.os.Build
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ManageSearch
import androidx.compose.material.icons.automirrored.rounded.ManageSearch
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.R
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.LocalVeloxListAnim
import com.velox.player.ui.theme.LocalVeloxLoadingStyle
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.delay
import java.util.Locale
import kotlin.math.PI
import kotlin.math.sin

/**
 * True 0ms Yamby-grade Spring Bounce modifier: triggers on initial finger-down
 * even inside LazyRow/LazyColumn scroll containers and springs back smoothly.
 */
@OptIn(ExperimentalFoundationApi::class)
fun Modifier.bounceClickable(
    scaleDown: Float = 0.93f,
    onLongClick: (() -> Unit)? = null,
    onClick: () -> Unit,
): Modifier = composed {
    val animEnabled = LocalVeloxListAnim.current
    var pressed by remember { mutableStateOf(false) }
    val scale by animateFloatAsState(
        targetValue = if (pressed && animEnabled) scaleDown else 1f,
        animationSpec = spring(
            dampingRatio = 0.48f,
            stiffness = 440f,
        ),
        label = "yambyBounce",
    )
    val base = this
        .graphicsLayer {
            scaleX = scale
            scaleY = scale
        }
        .pointerInput(animEnabled) {
            if (!animEnabled) return@pointerInput
            awaitEachGesture {
                awaitFirstDown(requireUnconsumed = false)
                pressed = true
                waitForUpOrCancellation()
                pressed = false
            }
        }
    if (onLongClick != null) {
        base.combinedClickable(
            interactionSource = remember { MutableInteractionSource() },
            indication = null,
            onLongClick = onLongClick,
            onClick = onClick,
        )
    } else {
        base.clickable(
            interactionSource = remember { MutableInteractionSource() },
            indication = null,
            onClick = onClick,
        )
    }
}

/** 120FPS customizable Expressive Loader ("dots" / "ring" / "wave") honoring theme accent. */
@Composable
fun VeloxExpressiveLoader(
    modifier: Modifier = Modifier,
    dotSize: Dp = 9.dp,
) {
    val style = LocalVeloxLoadingStyle.current
    val accent = LocalVeloxAccent.current

    if (style == "ring") {
        CircularProgressIndicator(
            color = accent,
            strokeWidth = 3.dp,
            modifier = modifier.size(dotSize * 3.5f),
        )
        return
    }

    val infinite = rememberInfiniteTransition(label = "veloxLoader")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = (2f * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1050, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "loaderPhase",
    )
    val colors = listOf(
        accent,
        accent.copy(alpha = 0.8f),
        VeloxColors.Indigo,
        accent,
    )
    if (style == "wave") {
        Row(
            modifier = modifier,
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            colors.forEachIndexed { idx, color ->
                val wave = (sin(phase - idx * 0.82f) + 1f) / 2f
                val barH = (dotSize * (1.2f + wave * 2.0f))
                Box(
                    modifier = Modifier
                        .width((dotSize * 0.52f).coerceAtLeast(3.dp))
                        .height(barH)
                        .clip(CircleShape)
                        .background(color.copy(alpha = 0.65f + wave * 0.35f)),
                )
            }
        }
        return
    }

    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        colors.forEachIndexed { idx, color ->
            val wave = sin(phase - idx * 0.78f)
            val dy = -wave * 7f
            val scale = 0.78f + ((wave + 1f) / 2f) * 0.34f
            Box(
                modifier = Modifier
                    .size(dotSize)
                    .graphicsLayer {
                        translationY = dy
                        scaleX = scale
                        scaleY = scale
                        alpha = 0.55f + ((wave + 1f) / 2f) * 0.45f
                    }
                    .clip(CircleShape)
                    .background(color),
            )
        }
    }
}

/**
 * Classic Velox v1.7.0 Cinematic OLED Indigo-Violet Splash Launch Overlay (~1.8s).
 * Features radial Indigo-Violet glow, easeOutBack logo reveal with diagonal metallic sheen,
 * gradient VELOX wordmark + CINEMA STREAMING subtitle, and smooth zoom-fade exit.
 */
@Composable
fun VeloxSplashOverlay(
    visible: Boolean,
    isReady: Boolean = true,
    onFinished: () -> Unit,
) {
    if (!visible) return

    val readyState = rememberUpdatedState(isReady)
    val introProgress = remember { Animatable(0f) }
    val exitProgress = remember { Animatable(0f) }

    LaunchedEffect(Unit) {
        introProgress.animateTo(1f, animationSpec = tween(durationMillis = 1450, easing = LinearEasing))
        var waitedMs = 0
        while (!readyState.value && waitedMs < 1750) {
            delay(50)
            waitedMs += 50
        }
        exitProgress.animateTo(1f, animationSpec = tween(durationMillis = 360, easing = LinearEasing))
        onFinished()
    }

    val t = introProgress.value
    val exitRaw = exitProgress.value
    val exitT = if (exitRaw < 0.5f) 4f * exitRaw * exitRaw * exitRaw
    else 1f - (-2f * exitRaw + 2f).let { it * it * it } / 2f

    fun easeOutCubic(x: Float): Float = 1f - (1f - x).let { it * it * it }
    fun easeInOutCubic(x: Float): Float = if (x < 0.5f) 4f * x * x * x else 1f - (-2f * x + 2f).let { it * it * it } / 2f
    fun easeOutBack(x: Float): Float {
        val c1 = 1.70158f
        val c3 = c1 + 1f
        val xm = x - 1f
        return 1f + c3 * xm * xm * xm + c1 * xm * xm
    }

    val glowT = easeOutCubic((t / 0.72f).coerceIn(0f, 1f))
    val glowScale = 0.45f + glowT * 0.75f
    val glowAlpha = (glowT * 0.92f).coerceIn(0f, 0.92f)

    val iconT = easeOutBack(((t - 0.05f) / 0.46f).coerceIn(0f, 1f))
    val iconAlpha = ((t - 0.05f) / 0.24f).coerceIn(0f, 1f)
    val iconScale = 0.68f + iconT * 0.32f

    val sheenT = easeInOutCubic(((t - 0.42f) / 0.44f).coerceIn(0f, 1f))
    val wordT = easeOutCubic(((t - 0.28f) / 0.36f).coerceIn(0f, 1f))
    val subT = easeOutCubic(((t - 0.40f) / 0.32f).coerceIn(0f, 1f))

    val overallAlpha = (1f - exitT).coerceIn(0f, 1f)
    val overallScale = 1f + exitT * 0.09f

    Box(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer {
                alpha = overallAlpha
                scaleX = overallScale
                scaleY = overallScale
            }
            .background(VeloxColors.OledBlack),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(260.dp)
                .graphicsLayer {
                    scaleX = glowScale
                    scaleY = glowScale
                    alpha = glowAlpha
                }
                .background(
                    Brush.radialGradient(
                        0f to Color(0x586366F1),
                        0.55f to Color(0x287C3AED),
                        1f to Color.Transparent,
                    ),
                ),
        )
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier
                    .size(96.dp)
                    .graphicsLayer {
                        alpha = iconAlpha
                        scaleX = iconScale
                        scaleY = iconScale
                    }
                    .clip(RoundedCornerShape(24.dp))
                    .border(1.dp, Color(0x38FFFFFF), RoundedCornerShape(24.dp)),
            ) {
                Image(
                    painter = painterResource(R.drawable.velox_logo),
                    contentDescription = "Velox",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
                if (t in 0.42f..0.88f) {
                    Box(
                        modifier = Modifier
                            .offset(x = (-90 + sheenT * 240).dp, y = (-20).dp)
                            .width(48.dp)
                            .height(140.dp)
                            .graphicsLayer { rotationZ = 15f }
                            .background(
                                Brush.horizontalGradient(
                                    listOf(
                                        Color.Transparent,
                                        Color.White.copy(alpha = 0.42f),
                                        Color.Transparent,
                                    ),
                                ),
                            ),
                    )
                }
            }
            Spacer(Modifier.height(18.dp))
            Text(
                text = "VELOX",
                style = TextStyle(
                    brush = Brush.linearGradient(
                        listOf(
                            Color.White,
                            Color(0xFFA9ACFF),
                            Color(0xFFD3A6FF),
                        ),
                    ),
                    fontSize = 24.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 6.5.sp,
                ),
                modifier = Modifier.graphicsLayer {
                    alpha = wordT
                    translationY = (1f - wordT) * 24f
                },
            )
            Spacer(Modifier.height(5.dp))
            Text(
                text = "CINEMA STREAMING",
                color = VeloxColors.Muted,
                fontSize = 10.5.sp,
                fontWeight = FontWeight.SemiBold,
                letterSpacing = 2.6.sp,
                modifier = Modifier.graphicsLayer {
                    alpha = subT
                    translationY = (1f - subT) * 16f
                },
            )
        }
    }
}

/** Yamby signature wavy progress line used on Continue Watching & Episode cards. */
@Composable
fun VeloxMiniWavyProgress(
    progress: Float,
    modifier: Modifier = Modifier,
) {
    val clamped = progress.coerceIn(0f, 1f)
    Canvas(modifier = modifier.height(8.dp)) {
        val midY = size.height / 2f
        val activeW = size.width * clamped
        drawLine(
            color = Color(0x45FFFFFF),
            start = Offset(activeW, midY),
            end = Offset(size.width, midY),
            strokeWidth = 2.4.dp.toPx(),
            cap = StrokeCap.Round,
        )
        if (activeW > 1f) {
            val path = Path()
            val amp = 1.9.dp.toPx()
            val waveLen = 14.dp.toPx()
            val steps = (activeW / 2.5f).toInt().coerceAtLeast(1)
            for (i in 0..steps) {
                val x = (i.toFloat() / steps) * activeW
                val y = midY + amp * sin((x / waveLen) * 2f * PI.toFloat())
                if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
            }
            drawPath(
                path = path,
                color = VeloxColors.SkyAccent,
                style = Stroke(width = 2.6.dp.toPx(), cap = StrokeCap.Round),
            )
        }
    }
}

/**
 * Exact Yamby poster overlays (ec.AbstractC1709.m5013):
 * - Top-right: 21dp navy pill/circle showing episode count (or check when played)
 * - Bottom-right: 38dp diagonal triangle with -45° rotated rating numeral
 */
@Composable
fun BoxScope.YambyPosterOverlays(
    item: MediaItem,
    showRating: Boolean = true,
) {
    val epCount = if (item.isSeries) {
        item.unplayedItemCount ?: item.episodeCount
    } else {
        (item.unplayedItemCount ?: item.episodeCount)?.takeIf { it > 1 }
    }
    if (item.played) {
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(3.dp)
                .size(21.dp)
                .clip(CircleShape)
                .background(Color(0xFF234B7A)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Rounded.Check,
                contentDescription = null,
                tint = Color(0xFFD3E4FF),
                modifier = Modifier.size(13.dp),
            )
        }
    } else if (epCount != null && epCount > 0) {
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(3.dp)
                .defaultMinSize(minWidth = 21.dp, minHeight = 21.dp)
                .clip(CircleShape)
                .background(Color(0xFF234B7A))
                .padding(horizontal = if (epCount >= 100) 5.dp else 4.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = "$epCount",
                color = Color(0xFFD3E4FF),
                fontSize = if (epCount >= 100) 10.sp else 11.5.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
            )
        }
    }

    if (showRating && item.communityRating != null && item.communityRating > 0.0) {
        val ratingText = if (item.communityRating >= 9.95) {
            "10"
        } else {
            String.format(Locale.US, "%.1f", item.communityRating)
        }
        Box(
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .size(38.dp)
                .drawBehind {
                    val p = Path().apply {
                        moveTo(size.width, 0f)
                        lineTo(size.width, size.height)
                        lineTo(0f, size.height)
                        close()
                    }
                    drawPath(p, color = Color(0xFFC4D5E8))
                },
        ) {
            Text(
                text = ratingText,
                color = Color(0xFF0E1B2B),
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(end = 3.dp, bottom = 3.dp)
                    .rotate(-45f),
            )
        }
    }
}

@Composable
fun VeloxPosterCard(
    item: MediaItem,
    api: MediaServerApi,
    showRating: Boolean = true,
    width: Dp = 100.dp,
    blurRating: String = "",
    blurRadius: Float = 16f,
    centerText: Boolean = false,
    onClick: () -> Unit,
) {
    val imgUrl = remember(item.id, item.primaryImageTag) {
        api.buildImageUrl(item.id, "Primary", item.primaryImageTag, 360)
    }
    val shouldBlur = remember(item.officialRating, blurRating) {
        if (blurRating.isBlank() || item.officialRating.isNullOrBlank()) false
        else {
            val rating = item.officialRating.trim().lowercase(Locale.US)
            blurRating.split(",")
                .map { it.trim().lowercase(Locale.US) }
                .filter { it.isNotEmpty() }
                .any { rating == it || rating.contains(it) }
        }
    }
    Column(
        modifier = Modifier
            .width(width)
            .bounceClickable(onClick = onClick),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(2f / 3f)
                .clip(RoundedCornerShape(8.dp))
                .background(VeloxColors.Elevated),
        ) {
            AsyncImage(
                model = imgUrl,
                contentDescription = item.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .then(
                        if (shouldBlur && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            Modifier.blur(blurRadius.dp)
                        } else Modifier,
                    ),
            )
            if (shouldBlur) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) Color(0x33000000)
                            else Color(0xDD11131C),
                        ),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .background(Color(0x99000000))
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = item.officialRating?.uppercase(Locale.US) ?: "18+",
                            color = Color.White,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }
            }
            YambyPosterOverlays(item = item, showRating = showRating)
        }
        Spacer(Modifier.height(6.dp))
        Text(
            text = item.name,
            color = VeloxColors.Foreground,
            fontSize = 12.5.sp,
            fontWeight = if (centerText) FontWeight.Normal else FontWeight.Medium,
            textAlign = if (centerText) TextAlign.Center else TextAlign.Start,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.fillMaxWidth(),
        )
        if (item.effectiveYear != null) {
            Text(
                text = "${item.effectiveYear}",
                color = VeloxColors.Muted,
                fontSize = 11.5.sp,
                textAlign = if (centerText) TextAlign.Center else TextAlign.Start,
                maxLines = 1,
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

@Composable
fun VeloxContinueCard(
    item: MediaItem,
    api: MediaServerApi,
    strings: VeloxStrings,
    useEpThumb: Boolean = false,
    onClick: () -> Unit,
) {
    val accent = LocalVeloxAccent.current
    val usePrimaryEp = useEpThumb && item.isEpisode && item.primaryImageTag != null
    val thumbId = when {
        usePrimaryEp -> item.id
        item.backdropImageTag != null -> item.id
        item.parentBackdropItemId != null -> item.parentBackdropItemId
        else -> item.id
    }
    val thumbType = if (usePrimaryEp) "Primary"
    else if (item.backdropImageTag != null || item.parentBackdropImageTag != null) "Backdrop"
    else "Primary"
    val thumbTag = if (usePrimaryEp) item.primaryImageTag
    else item.backdropImageTag ?: item.parentBackdropImageTag ?: item.primaryImageTag
    val url = remember(thumbId, thumbType, thumbTag) {
        api.buildImageUrl(thumbId, thumbType, thumbTag, 540)
    }

    Column(
        modifier = Modifier
            .width(180.dp)
            .bounceClickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(100.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(VeloxColors.Elevated)
                .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(10.dp)),
        ) {
            AsyncImage(
                model = url,
                contentDescription = item.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(
                        Brush.verticalGradient(
                            0.55f to Color.Transparent,
                            1f to Color(0xB8000000),
                        ),
                    ),
            )
            val remSec = item.remainingSeconds
            if (remSec > 0) {
                val mins = remSec / 60
                val secs = remSec % 60
                val remLabel = if (strings.isThai) {
                    if (mins >= 60) "เหลือ: ${mins / 60}ชม. ${mins % 60}น."
                    else "เหลือ: ${mins}น. ${secs}วิ."
                } else {
                    strings.remainingLabel(remSec)
                }
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 8.dp, bottom = 10.dp)
                        .clip(RoundedCornerShape(7.dp))
                        .background(accent.copy(alpha = 0.30f))
                        .border(0.5.dp, accent.copy(alpha = 0.45f), RoundedCornerShape(7.dp))
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                ) {
                    Text(
                        text = remLabel,
                        color = Color(0xFFE6F2FF),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
            }
            if (item.progressFraction > 0f) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .fillMaxWidth()
                        .height(3.dp)
                        .background(Color(0x45FFFFFF)),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(item.progressFraction.coerceIn(0f, 1f))
                            .height(3.dp)
                            .background(accent),
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Text(
            text = if (item.isEpisode && !item.seriesName.isNullOrBlank()) item.seriesName else item.name,
            color = VeloxColors.Foreground,
            fontSize = 13.5.sp,
            fontWeight = FontWeight.Medium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth(),
        )
        val subLine = when {
            item.isEpisode -> "${item.episodeCode} : ${item.name}"
            item.effectiveYear != null -> "${item.effectiveYear}"
            else -> ""
        }
        if (subLine.isNotBlank()) {
            Text(
                text = subLine,
                color = VeloxColors.Muted,
                fontSize = 11.5.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

/** Exact Yamby Floating Pill or Docked Bottom Navigation supporting auto-hide on scroll. */
@Composable
fun VeloxFloatingNavBar(
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
    floating: Boolean = true,
    hidden: Boolean = false,
) {
    val accent = LocalVeloxAccent.current
    val items = listOf(
        Triple(Icons.Rounded.Home, Icons.Outlined.Home, "Home"),
        Triple(Icons.AutoMirrored.Rounded.ManageSearch, Icons.AutoMirrored.Outlined.ManageSearch, "Search"),
        Triple(Icons.Rounded.Star, Icons.Outlined.StarOutline, "Favorites"),
    )

    if (!floating) {
        Surface(
            color = VeloxColors.Surface,
            modifier = modifier
                .fillMaxWidth()
                .border(0.6.dp, VeloxColors.CardBorder),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .height(60.dp),
                horizontalArrangement = Arrangement.SpaceEvenly,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                items.forEachIndexed { idx, (activeIcon, idleIcon, desc) ->
                    val selected = idx == selectedIndex
                    val tint by animateColorAsState(
                        targetValue = if (selected) accent else Color(0xFFB4BCD0),
                        label = "dockNavTint",
                    )
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(if (selected) accent.copy(alpha = 0.18f) else Color.Transparent)
                            .bounceClickable(scaleDown = 0.88f) { onSelect(idx) }
                            .padding(horizontal = 24.dp, vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = if (selected) activeIcon else idleIcon,
                            contentDescription = desc,
                            tint = tint,
                            modifier = Modifier.size(24.dp),
                        )
                    }
                }
            }
        }
        return
    }

    val slotSize = 48.dp
    val slotGap = 8.dp
    val indicatorOffset by animateDpAsState(
        targetValue = (slotSize + slotGap) * selectedIndex,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioLowBouncy,
            stiffness = Spring.StiffnessMediumLow,
        ),
        label = "pillSlide",
    )
    val slideY by animateDpAsState(
        targetValue = if (hidden) 140.dp else 0.dp,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioNoBouncy,
            stiffness = Spring.StiffnessMediumLow,
        ),
        label = "pillHideY",
    )
    val pillAlpha by animateFloatAsState(
        targetValue = if (hidden) 0f else 1f,
        animationSpec = tween(durationMillis = 180),
        label = "pillHideAlpha",
    )

    Box(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(bottom = 12.dp)
            .offset(y = slideY)
            .graphicsLayer { alpha = pillAlpha },
        contentAlignment = Alignment.Center,
    ) {
        Surface(
            shape = CircleShape,
            color = VeloxColors.PillNavBg,
            shadowElevation = 14.dp,
        ) {
            Box(modifier = Modifier.padding(horizontal = 7.dp, vertical = 5.dp)) {
                // Sliding circular spring highlight
                Box(
                    modifier = Modifier
                        .offset(x = indicatorOffset)
                        .size(slotSize)
                        .clip(CircleShape)
                        .background(Color(0xFF1F3854)),
                )
                Row(
                    horizontalArrangement = Arrangement.spacedBy(slotGap),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    items.forEachIndexed { idx, (activeIcon, idleIcon, desc) ->
                        val selected = idx == selectedIndex
                        val tint by animateColorAsState(
                            targetValue = if (selected) Color.White else Color(0xFFD0D6E0),
                            label = "navTint",
                        )
                        Box(
                            modifier = Modifier
                                .size(slotSize)
                                .clip(CircleShape)
                                .bounceClickable(scaleDown = 0.88f) { onSelect(idx) },
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                imageVector = if (selected) activeIcon else idleIcon,
                                contentDescription = desc,
                                tint = tint,
                                modifier = Modifier.size(24.dp),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun VeloxWavySeekbar(
    progress: Float,
    isPlaying: Boolean,
    onSeek: (Float) -> Unit,
    modifier: Modifier = Modifier,
) {
    val infinite = rememberInfiniteTransition(label = "wave")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = (2f * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1400, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "wavePhase",
    )
    val clamped = progress.coerceIn(0f, 1f)

    Canvas(
        modifier = modifier
            .height(28.dp)
            .pointerInput(Unit) {
                detectTapGestures { offset ->
                    val frac = (offset.x / size.width.toFloat()).coerceIn(0f, 1f)
                    onSeek(frac)
                }
            }
            .pointerInput(Unit) {
                detectHorizontalDragGestures { change, _ ->
                    change.consume()
                    val frac = (change.position.x / size.width.toFloat()).coerceIn(0f, 1f)
                    onSeek(frac)
                }
            },
    ) {
        val midY = size.height / 2f
        val thumbX = size.width * clamped
        drawLine(
            color = Color(0x4DFFFFFF),
            start = Offset(thumbX, midY),
            end = Offset(size.width, midY),
            strokeWidth = 3.2.dp.toPx(),
            cap = StrokeCap.Round,
        )
        val path = Path()
        val amp = if (isPlaying) 2.6.dp.toPx() else 0f
        val waveLen = 22.dp.toPx()
        val steps = (thumbX / 3f).toInt().coerceAtLeast(1)
        for (i in 0..steps) {
            val x = (i.toFloat() / steps) * thumbX
            val y = midY + amp * sin((x / waveLen) * 2f * PI.toFloat() + phase)
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        drawPath(
            path = path,
            color = VeloxColors.SkyAccent,
            style = Stroke(width = 3.4.dp.toPx(), cap = StrokeCap.Round),
        )
        drawLine(
            color = Color.White,
            start = Offset(thumbX, midY - 9.dp.toPx()),
            end = Offset(thumbX, midY + 9.dp.toPx()),
            strokeWidth = 3.5.dp.toPx(),
            cap = StrokeCap.Round,
        )
    }
}

data class YambyTrackRow<T>(
    val value: T,
    val primary: String,
    val secondary: String? = null,
    val selected: Boolean = false,
)

@Composable
fun <T> YambyTrackPopup(
    rows: List<YambyTrackRow<T>>,
    onDismiss: () -> Unit,
    onSelect: (T) -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0x1C000000))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                onClick = onDismiss,
            )
            .padding(start = 16.dp, top = 14.dp, end = 44.dp, bottom = 68.dp),
        contentAlignment = Alignment.BottomEnd,
    ) {
        Surface(
            color = Color(0xF01B1F27),
            shape = RoundedCornerShape(12.dp),
            shadowElevation = 14.dp,
            modifier = Modifier
                .width(264.dp)
                .heightIn(max = 360.dp)
                .border(0.7.dp, Color(0x24FFFFFF), RoundedCornerShape(12.dp)),
        ) {
            LazyColumn {
                itemsIndexed(rows) { idx, row ->
                    if (idx > 0) {
                        HorizontalDivider(thickness = 0.6.dp, color = Color(0x1CFFFFFF))
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                onSelect(row.value)
                                onDismiss()
                            }
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(modifier = Modifier.width(24.dp)) {
                            if (row.selected) {
                                Icon(
                                    imageVector = Icons.Rounded.Check,
                                    contentDescription = null,
                                    tint = VeloxColors.SkyAccent,
                                    modifier = Modifier.size(17.dp),
                                )
                            }
                        }
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = row.primary,
                                color = if (row.selected) VeloxColors.SkyAccent else Color(0xF0FFFFFF),
                                fontSize = 14.5.sp,
                                fontWeight = if (row.selected) FontWeight.SemiBold else FontWeight.Normal,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            if (!row.secondary.isNullOrBlank()) {
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = row.secondary,
                                    color = if (row.selected) VeloxColors.SkyAccent.copy(alpha = 0.85f) else VeloxColors.Muted,
                                    fontSize = 12.sp,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
