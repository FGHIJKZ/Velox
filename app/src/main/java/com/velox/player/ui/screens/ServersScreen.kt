package com.velox.player.ui.screens

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velox.player.R
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.ServerProfile
import com.velox.player.data.storage.VeloxPrefs
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.launch

@Composable
fun ServersScreen(
    servers: List<ServerProfile>,
    prefs: VeloxPrefs,
    strings: VeloxStrings,
    canPop: Boolean,
    onBack: () -> Unit,
    onConnected: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var showAddDialog by remember { mutableStateOf(servers.isEmpty()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding()
            .padding(horizontal = 16.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (canPop) {
                IconButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = null, tint = Color.White)
                }
            }
            Text(
                text = strings.servers,
                color = Color.White,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f),
            )
            IconButton(onClick = { showAddDialog = true }) {
                Icon(Icons.Rounded.Add, contentDescription = strings.addServer, tint = VeloxColors.SkyAccent)
            }
        }

        if (servers.isEmpty()) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Image(
                        painter = painterResource(R.drawable.velox_logo),
                        contentDescription = "Velox",
                        modifier = Modifier
                            .size(84.dp)
                            .clip(RoundedCornerShape(22.dp)),
                    )
                    Spacer(Modifier.height(16.dp))
                    Text(
                        text = if (strings.isThai) "ยินดีต้อนรับสู่ Velox 2.0" else "Welcome to Velox 2.0",
                        color = Color.White,
                        fontSize = 22.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = if (strings.isThai) "เชื่อมต่อเซิร์ฟเวอร์ Emby หรือ Jellyfin เพื่อเริ่มรับชม" else "Connect your Emby or Jellyfin server to start",
                        color = VeloxColors.Muted,
                        fontSize = 14.sp,
                    )
                    Spacer(Modifier.height(22.dp))
                    Button(
                        onClick = { showAddDialog = true },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = VeloxColors.SkyAccent,
                            contentColor = VeloxColors.OnSkyAccent,
                        ),
                        shape = RoundedCornerShape(14.dp),
                    ) {
                        Icon(Icons.Rounded.Add, contentDescription = null)
                        Spacer(Modifier.width(6.dp))
                        Text(strings.addServer, fontWeight = FontWeight.Bold)
                    }
                }
            }
        } else {
            LazyColumn(
                verticalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier.padding(top = 8.dp),
            ) {
                items(servers, key = { it.id }) { srv ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(VeloxColors.Surface)
                            .border(
                                width = if (srv.isActive) 1.2.dp else 0.8.dp,
                                color = if (srv.isActive) VeloxColors.SkyAccent else VeloxColors.CardBorder,
                                shape = RoundedCornerShape(14.dp),
                            )
                            .clickable {
                                scope.launch {
                                    prefs.setActiveServer(srv.id)
                                    onConnected()
                                }
                            }
                            .padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = if (srv.isActive) Icons.Rounded.CheckCircle else Icons.Rounded.Dns,
                            contentDescription = null,
                            tint = if (srv.isActive) VeloxColors.Emerald else VeloxColors.Muted,
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "${srv.name} (${srv.serverType.label})",
                                color = Color.White,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                            Text(
                                text = "${srv.username} • ${srv.baseUrl}",
                                color = VeloxColors.Muted,
                                fontSize = 12.5.sp,
                            )
                        }
                        IconButton(
                            onClick = {
                                scope.launch { prefs.deleteServer(srv.id) }
                            },
                        ) {
                            Icon(Icons.Rounded.DeleteOutline, contentDescription = null, tint = VeloxColors.Muted)
                        }
                    }
                }
            }
        }
    }

    if (showAddDialog) {
        var url by remember { mutableStateOf("") }
        var username by remember { mutableStateOf("") }
        var password by remember { mutableStateOf("") }
        var allowSsl by remember { mutableStateOf(true) }
        var loading by remember { mutableStateOf(false) }
        var err by remember { mutableStateOf<String?>(null) }

        AlertDialog(
            onDismissRequest = { if (!loading) showAddDialog = false },
            containerColor = VeloxColors.Surface,
            title = { Text(strings.addServer, color = Color.White, fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = url,
                        onValueChange = { url = it },
                        label = { Text(if (strings.isThai) "ที่อยู่เซิร์ฟเวอร์ (URL)" else "Server URL") },
                        placeholder = { Text("https://emby.example.com:8920") },
                        singleLine = true,
                    )
                    OutlinedTextField(
                        value = username,
                        onValueChange = { username = it },
                        label = { Text(if (strings.isThai) "ชื่อผู้ใช้" else "Username") },
                        singleLine = true,
                    )
                    OutlinedTextField(
                        value = password,
                        onValueChange = { password = it },
                        label = { Text(if (strings.isThai) "รหัสผ่าน" else "Password") },
                        visualTransformation = PasswordVisualTransformation(),
                        singleLine = true,
                    )
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = if (strings.isThai) "ข้ามการตรวจสอบ SSL" else "Allow self-signed SSL",
                            color = VeloxColors.Muted,
                            fontSize = 13.sp,
                            modifier = Modifier.weight(1f),
                        )
                        Switch(checked = allowSsl, onCheckedChange = { allowSsl = it })
                    }
                    if (err != null) {
                        Text(err!!, color = VeloxColors.Destructive, fontSize = 12.5.sp)
                    }
                }
            },
            confirmButton = {
                Button(
                    enabled = !loading,
                    onClick = {
                        scope.launch {
                            loading = true
                            err = null
                            runCatching {
                                MediaServerApi.login(url, username, password, allowSsl)
                            }.onSuccess { profile ->
                                prefs.upsertServer(profile)
                                showAddDialog = false
                                onConnected()
                            }.onFailure { e ->
                                err = e.message ?: "เชื่อมต่อไม่สำเร็จ"
                            }
                            loading = false
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = VeloxColors.SkyAccent,
                        contentColor = VeloxColors.OnSkyAccent,
                    ),
                ) {
                    if (loading) {
                        CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = VeloxColors.OnSkyAccent)
                    } else {
                        Text(strings.connect, fontWeight = FontWeight.Bold)
                    }
                }
            },
            dismissButton = {
                TextButton(enabled = !loading, onClick = { showAddDialog = false }) {
                    Text(strings.cancel, color = VeloxColors.Muted)
                }
            },
        )
    }
}
