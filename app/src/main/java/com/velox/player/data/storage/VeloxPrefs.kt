package com.velox.player.data.storage

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.ServerProfile
import com.velox.player.data.model.VeloxBackupPayload
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

private val Context.veloxDataStore by preferencesDataStore(name = "velox_native_prefs")

class VeloxPrefs(private val context: Context) {
    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
        prettyPrint = true
    }

    private val keyServers = stringPreferencesKey("servers_json")
    private val keySettings = stringPreferencesKey("settings_json")
    private val bootPrefs = context.getSharedPreferences("velox_boot", Context.MODE_PRIVATE)

    val serversFlow: Flow<List<ServerProfile>> = context.veloxDataStore.data.map { prefs ->
        val raw = prefs[keyServers] ?: return@map emptyList()
        runCatching { json.decodeFromString<List<ServerProfile>>(raw) }.getOrDefault(emptyList())
    }

    val settingsFlow: Flow<AppSettings> = context.veloxDataStore.data.map { prefs ->
        val raw = prefs[keySettings] ?: return@map AppSettings()
        runCatching { json.decodeFromString<AppSettings>(raw) }.getOrDefault(AppSettings())
    }

    suspend fun getServers(): List<ServerProfile> = serversFlow.first()

    suspend fun getActiveServer(): ServerProfile? {
        val list = getServers()
        return list.firstOrNull { it.isActive } ?: list.firstOrNull()
    }

    suspend fun upsertServer(server: ServerProfile) {
        val current = getServers().toMutableList()
        val deactivated = current.map { it.copy(isActive = false) }.toMutableList()
        val idx = deactivated.indexOfFirst { it.id == server.id }
        if (idx >= 0) {
            deactivated[idx] = server.copy(isActive = true)
        } else {
            deactivated.add(server.copy(isActive = true))
        }
        saveServers(deactivated)
    }

    suspend fun setActiveServer(serverId: String) {
        val updated = getServers().map { it.copy(isActive = it.id == serverId) }
        saveServers(updated)
    }

    suspend fun toggleHiddenLibrary(serverId: String, libraryId: String) {
        val updated = getServers().map { srv ->
            if (srv.id != serverId) srv
            else {
                val next = if (libraryId in srv.hiddenLibraryIds) {
                    srv.hiddenLibraryIds - libraryId
                } else {
                    srv.hiddenLibraryIds + libraryId
                }
                srv.copy(hiddenLibraryIds = next)
            }
        }
        saveServers(updated)
    }

    suspend fun deleteServer(serverId: String) {
        val remaining = getServers().filterNot { it.id == serverId }.toMutableList()
        if (remaining.isNotEmpty() && remaining.none { it.isActive }) {
            remaining[0] = remaining[0].copy(isActive = true)
        }
        saveServers(remaining)
    }

    private suspend fun saveServers(servers: List<ServerProfile>) {
        context.veloxDataStore.edit { it[keyServers] = json.encodeToString(servers) }
    }

    suspend fun getSettings(): AppSettings = settingsFlow.first()

    suspend fun updateSettings(transform: (AppSettings) -> AppSettings) {
        val next = transform(getSettings())
        syncBootPrefs(next)
        context.veloxDataStore.edit { it[keySettings] = json.encodeToString(next) }
    }

    private fun syncBootPrefs(settings: AppSettings) {
        bootPrefs.edit()
            .putInt("image_cache_limit_mb", settings.imageCacheLimitMb)
            .putBoolean("ignore_ssl_errors", settings.ignoreSslErrors)
            .apply()
    }

    suspend fun exportBackupJson(): String {
        val payload = VeloxBackupPayload(
            version = 1,
            settings = getSettings(),
            servers = getServers(),
        )
        return json.encodeToString(payload)
    }

    suspend fun importBackupJson(raw: String): Result<Unit> = runCatching {
        val trimmed = raw.trim()
        require(trimmed.startsWith("{")) { "Invalid JSON backup" }
        val payload = json.decodeFromString<VeloxBackupPayload>(trimmed)
        syncBootPrefs(payload.settings)
        context.veloxDataStore.edit {
            it[keySettings] = json.encodeToString(payload.settings)
            if (payload.servers.isNotEmpty()) {
                it[keyServers] = json.encodeToString(payload.servers)
            }
        }
    }
}
