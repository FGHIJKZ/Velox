package com.velox.player.ui.i18n

class VeloxStrings(val isThai: Boolean) {
    val home get() = if (isThai) "หน้าหลัก" else "Home"
    val search get() = if (isThai) "ค้นหา" else "Search"
    val favorites get() = if (isThai) "รายการโปรด" else "Favorites"
    val library get() = if (isThai) "คลังสื่อ" else "Library"
    val settings get() = if (isThai) "ตั้งค่า" else "Settings"
    val servers get() = if (isThai) "เซิร์ฟเวอร์" else "Servers"
    val continueWatching get() = if (isThai) "ดูต่อ" else "Continue Watching"
    val myMedia get() = if (isThai) "คลังสื่อของฉัน" else "My Media"
    val latestAdded get() = if (isThai) "เพิ่มล่าสุด" else "Recently Added"
    val topMovies get() = if (isThai) "Top 10 ภาพยนตร์" else "Top 10 Movies"
    val topSeries get() = if (isThai) "Top 10 ซีรีส์" else "Top 10 Series"
    val movies get() = if (isThai) "ภาพยนตร์" else "Movies"
    val series get() = if (isThai) "ซีรีส์" else "Series"
    val episodes get() = if (isThai) "ตอน" else "Episodes"
    val castAndCrew get() = if (isThai) "นักแสดงและทีมงาน" else "Cast & Crew"
    val similar get() = if (isThai) "แนะนำสำหรับคุณ" else "More Like This"
    val play get() = if (isThai) "เล่น" else "Play"
    val resume get() = if (isThai) "เล่นต่อ" else "Resume"
    val more get() = if (isThai) "เพิ่มเติม" else "More"
    val subOff get() = if (isThai) "ปิดซับ" else "Off"
    val audioOff get() = if (isThai) "ปิดเสียง" else "Off"
    val addServer get() = if (isThai) "เพิ่มเซิร์ฟเวอร์" else "Add Server"
    val connect get() = if (isThai) "เชื่อมต่อ" else "Connect"
    val cancel get() = if (isThai) "ยกเลิก" else "Cancel"
    val checkUpdate get() = if (isThai) "ตรวจสอบการอัปเดต" else "Check for Updates"
    val noData get() = if (isThai) "ไม่พบรายการ" else "No items found"
    val allGenres get() = if (isThai) "ทุกแนว" else "All Genres"
    val readMore get() = if (isThai) "อ่านเพิ่มเติม" else "Read more"
    val showLess get() = if (isThai) "ย่อลง" else "Show less"

    fun remainingLabel(seconds: Long): String {
        val mins = seconds / 60
        val secs = seconds % 60
        return if (isThai) {
            if (mins >= 60) {
                val h = mins / 60
                val m = mins % 60
                "เหลือ: ${h}ชม. ${m}น."
            } else {
                "เหลือ: ${mins}น. ${secs}วิ."
            }
        } else {
            if (mins >= 60) "${mins / 60}h ${mins % 60}m left" else "${mins}m ${secs}s left"
        }
    }

    fun durationLabel(minutes: Int): String {
        return if (isThai) {
            if (minutes >= 60) "${minutes / 60}ชม. ${minutes % 60}น." else "$minutes นาที"
        } else {
            if (minutes >= 60) "${minutes / 60}h ${minutes % 60}m" else "${minutes}m"
        }
    }
}

fun localizeTrackLanguage(langCode: String?, fallbackTitle: String?, isThai: Boolean): String {
    val code = langCode.orEmpty().trim().lowercase()
    val raw = fallbackTitle.orEmpty().trim().lowercase()
    val key = when {
        code == "th" || code == "tha" || code.startsWith("th-") -> "th"
        code == "en" || code == "eng" || code.startsWith("en-") -> "en"
        code in listOf("zh", "chi", "zho", "cmn", "yue") || code.startsWith("zh-") -> "zh"
        code == "ja" || code == "jpn" || code.startsWith("ja-") -> "ja"
        code == "ko" || code == "kor" || code.startsWith("ko-") -> "ko"
        code == "id" || code == "ind" -> "id"
        code == "ms" || code == "msa" || code == "may" -> "ms"
        code == "vi" || code == "vie" -> "vi"
        code == "pt" || code == "por" -> "pt"
        code == "fr" || code == "fre" || code == "fra" -> "fr"
        code == "es" || code == "spa" -> "es"
        code == "ar" || code == "ara" -> "ar"
        code == "de" || code == "ger" || code == "deu" -> "de"
        code == "it" || code == "ita" -> "it"
        code == "ru" || code == "rus" -> "ru"
        raw.contains("thai") || raw.contains("ไทย") -> "th"
        raw.contains("chinese") || raw.contains("mandarin") || raw.contains("中文") -> "zh"
        raw.contains("japanese") || raw.contains("日本語") -> "ja"
        raw.contains("korean") || raw.contains("한국어") -> "ko"
        raw.contains("indonesia") -> "id"
        raw.contains("malay") -> "ms"
        raw.contains("vietnam") -> "vi"
        raw.contains("portug") -> "pt"
        raw.contains("french") -> "fr"
        raw.contains("spanish") -> "es"
        raw.contains("arabic") -> "ar"
        raw.contains("english") -> "en"
        else -> null
    }
    val thMap = mapOf(
        "th" to "ไทย", "en" to "อังกฤษ", "zh" to "จีน", "ja" to "ญี่ปุ่น",
        "ko" to "เกาหลี", "id" to "อินโดนีเซีย", "ms" to "มาเลย์", "vi" to "เวียดนาม",
        "pt" to "โปรตุเกส", "fr" to "ฝรั่งเศส", "es" to "สเปน", "ar" to "อาหรับ",
        "de" to "เยอรมัน", "it" to "อิตาลี", "ru" to "รัสเซีย",
    )
    val enMap = mapOf(
        "th" to "Thai", "en" to "English", "zh" to "Chinese", "ja" to "Japanese",
        "ko" to "Korean", "id" to "Indonesian", "ms" to "Malay", "vi" to "Vietnamese",
        "pt" to "Portuguese", "fr" to "French", "es" to "Spanish", "ar" to "Arabic",
        "de" to "German", "it" to "Italian", "ru" to "Russian",
    )
    if (key != null) return (if (isThai) thMap[key] else enMap[key]) ?: key.uppercase()
    if (code.isNotEmpty() && code != "und") return code.uppercase()
    return if (isThai) "ไม่ระบุภาษา" else "Unknown"
}

fun normalizeTrackCodec(raw: String?): String {
    val c = raw.orEmpty().trim().lowercase()
    return when {
        c.isEmpty() -> ""
        c.contains("subrip") || c == "srt" -> "subrip"
        c.contains("ass") || c.contains("ssa") -> "ass"
        c.contains("pgs") -> "pgs"
        c.contains("vtt") -> "vtt"
        c.contains("eac3") || c.contains("ec-3") -> "eac3"
        c.contains("ac3") || c.contains("ac-3") -> "ac3"
        c.contains("aac") || c.contains("mp4a") -> "aac"
        c.contains("dts") -> "dts"
        c.contains("truehd") -> "truehd"
        c.contains("flac") -> "flac"
        c.contains("opus") -> "opus"
        c.contains("/") -> c.substringAfterLast("/")
        else -> c
    }
}

fun formatYambyTrackLabels(
    language: String?,
    title: String?,
    codec: String?,
    isThai: Boolean,
    fallback: String? = null,
): Pair<String, String?> {
    val lang = localizeTrackLanguage(language, title, isThai)
    val cc = normalizeTrackCodec(codec)
    val primary = if (cc.isNotEmpty()) "$lang ($cc)" else lang
    val cleanTitle = title.orEmpty().trim()
    val secondary = when {
        cleanTitle.isNotEmpty() && !cleanTitle.equals(primary, true) && !cleanTitle.equals(lang, true) -> cleanTitle
        !fallback.isNullOrBlank() && !fallback.equals(primary, true) -> fallback.trim()
        else -> null
    }
    return primary to secondary
}
