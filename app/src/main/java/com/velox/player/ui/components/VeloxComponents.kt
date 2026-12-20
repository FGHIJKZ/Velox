package com.velox.player.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.theme.VeloxColors
import java.util.Locale
import kotlin.math.PI
import kotlin.math.sin

fun Modifier.bounceClickable(
    scaleDown: Float = 0.94f,
    onClick: () -> Unit,
): Modifier = composed {
    val interactionSource = remember { MutableInteractionSource() }
    val pressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(
        targetValue = if (pressed) scaleDown else 1f,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioMediumBouncy,
            stiffness = Spring.StiffnessMedium,
        ),
        label = "bounceScale",
    )
    this
        .graphicsLayer {
            scaleX = scale
            scaleY = scale
        }
        .clickable(
            interactionSource = interactionSource,
            indication = null,
            onClick = onClick,
        )
}

@Composable
fun VeloxPosterCard(
    item: MediaItem,
    api: MediaServerApi,
    showRating: Boolean = true,
    width: Dp = 114.dp,
    onClick: () -> Unit,
) {
    val imgUrl = remember(item.id, item.primaryImageTag) {
        if (item.primaryImageTag != null) api.buildImageUrl(item.id, "Primary", item.primaryImageTag, 360)
        else api.buildImageUrl(item.id, "Primary", null, 360)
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
                .clip(RoundedCornerShape(12.dp))
                .background(VeloxColors.Elevated)
                .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(12.dp)),
        ) {
            AsyncImage(
                model = imgUrl,
                contentDescription = item.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            val epCount = if (item.isSeries) (item.unplayedItemCount ?: item.episodeCount) else null
            if (epCount != null && epCount > 0) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(6.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color(0xD82563EB))
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                ) {
                    Text(
                        text = "$epCount",
                        color = Color.White,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
            if (showRating && item.communityRating != null && item.communityRating > 0.0) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .clip(RoundedCornerShape(topStart = 10.dp))
                        .background(Color(0xD80D1117))
                        .padding(horizontal = 7.dp, vertical = 3.dp),
                ) {
                    Text(
                        text = String.format(Locale.US, "%.1f", item.communityRating),
                        color = VeloxColors.SkyAccent,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.ExtraBold,
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Text(
            text = item.name,
            color = VeloxColors.Foreground,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        if (item.effectiveYear != null) {
            Text(
                text = "${item.effectiveYear}",
                color = VeloxColors.Muted,
                fontSize = 11.5.sp,
                maxLines = 1,
            )
        }
    }
}

@Composable
fun VeloxContinueCard(
    item: MediaItem,
    api: MediaServerApi,
    onClick: () -> Unit,
) {
    val thumbId = when {
        item.backdropImageTag != null -> item.id
        item.parentBackdropItemId != null -> item.parentBackdropItemId
        else -> item.id
    }
    val thumbType = when {
        item.backdropImageTag != null || item.parentBackdropImageTag != null -> "Backdrop"
        else -> "Primary"
    }
    val thumbTag = item.backdropImageTag ?: item.parentBackdropImageTag ?: item.primaryImageTag
    val url = remember(thumbId, thumbType, thumbTag) {
        api.buildImageUrl(thumbId, thumbType, thumbTag, 540)
    }

    Column(
        modifier = Modifier
            .width(216.dp)
            .bounceClickable(onClick = onClick),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(16f / 9f)
                .clip(RoundedCornerShape(12.dp))
                .background(VeloxColors.Elevated)
                .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(12.dp)),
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
                            1f to Color(0xCC000000),
                        ),
                    ),
            )
            val progress = item.progressFraction
            if (progress > 0f) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .fillMaxWidth()
                        .height(3.5.dp)
                        .background(Color(0x55FFFFFF)),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth(progress)
                            .height(3.5.dp)
                            .background(VeloxColors.SkyAccent),
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Text(
            text = if (item.isEpisode && !item.seriesName.isNullOrBlank()) item.seriesName else item.name,
            color = VeloxColors.Foreground,
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        if (item.isEpisode) {
            Text(
                text = "${item.episodeCode} : ${item.name}",
                color = VeloxColors.Muted,
                fontSize = 11.5.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
fun VeloxFloatingNavBar(
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val items = listOf(
        Triple(Icons.Rounded.Home, Icons.Outlined.Home, "Home"),
        Triple(Icons.Rounded.Search, Icons.Outlined.Search, "Search"),
        Triple(Icons.Rounded.Favorite, Icons.Outlined.FavoriteBorder, "Favorites"),
    )
    Box(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(bottom = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Surface(
            shape = CircleShape,
            color = VeloxColors.PillNavBg,
            shadowElevation = 12.dp,
            modifier = Modifier
                .border(0.8.dp, Color(0x28FFFFFF), CircleShape),
        ) {
            Row(
                modifier = Modifier.padding(horizontal = 8.dp, vertical = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                items.forEachIndexed { idx, (activeIcon, idleIcon, desc) ->
                    val selected = idx == selectedIndex
                    val bg by animateColorAsState(
                        targetValue = if (selected) Color(0xFF1D4ED8).copy(alpha = 0.42f) else Color.Transparent,
                        label = "navBg",
                    )
                    val tint by animateColorAsState(
                        targetValue = if (selected) VeloxColors.SkyAccent else Color(0xFFB4BCD0),
                        label = "navTint",
                    )
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(CircleShape)
                            .background(bg)
                            .bounceClickable(scaleDown = 0.88f) { onSelect(idx) },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = if (selected) activeIcon else idleIcon,
                            contentDescription = desc,
                            tint = tint,
                            modifier = Modifier.size(23.dp),
                        )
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

        // Inactive track
        drawLine(
            color = Color(0x4DFFFFFF),
            start = Offset(thumbX, midY),
            end = Offset(size.width, midY),
            strokeWidth = 3.2.dp.toPx(),
            cap = StrokeCap.Round,
        )

        // Active wavy track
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

        // Yamby vertical pill thumb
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
