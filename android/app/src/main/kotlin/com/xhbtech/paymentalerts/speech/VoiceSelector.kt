package com.xhbtech.paymentalerts.speech

enum class VoiceGender(val wireName: String) {
    FEMALE("female"),
    MALE("male"),
    UNKNOWN("unknown");

    companion object {
        fun fromWire(value: String?): VoiceGender = if (value == "male") MALE else FEMALE
    }
}

/** Engine-independent description of an installed TTS voice. */
data class VoiceInfo(
    val name: String,
    /** BCP-47 tag such as "ur-PK". */
    val languageTag: String,
    val quality: Int,
    val networkRequired: Boolean,
    val installed: Boolean,
    val features: Set<String>,
) {
    val language: String get() = languageTag.substringBefore('-').lowercase()
    val country: String get() = languageTag.substringAfter('-', "").uppercase()
}

/** Voice to use, and the pitch that makes it sound like the requested gender. */
data class VoiceChoice(val voiceName: String?, val pitch: Float, val gender: VoiceGender)

/**
 * Picks a voice for a language and gender.
 *
 * Android has no official gender field for voices, so it is detected from the
 * engine's feature flags, the voice name, or known Google voice codes. Many
 * phones only have one voice per language (often female, especially for Urdu);
 * then the requested gender is produced by changing the pitch. A voice the
 * user picked explicitly is always used as is.
 */
object VoiceSelector {
    const val MALE_PITCH = 0.75f
    const val FEMALE_PITCH = 1.25f

    /**
     * Google TTS voice codes ("en-us-x-iom-local" -> "iom") whose gender is
     * known. Best effort: engines change, and anything unknown falls back to
     * pitch adjustment or the user's own choice.
     */
    private val googleCodes = mapOf(
        "sfg" to VoiceGender.FEMALE, "iob" to VoiceGender.FEMALE, "tpc" to VoiceGender.FEMALE,
        "tpf" to VoiceGender.FEMALE, "iog" to VoiceGender.MALE, "iol" to VoiceGender.MALE,
        "iom" to VoiceGender.MALE, "tpd" to VoiceGender.MALE,
    )

    private val googleName = Regex("^[a-z]{2,3}-[a-z]{2}-x-([a-z]{3})(?:-.*)?$")

    fun guessGender(voice: VoiceInfo): VoiceGender {
        val flags = voice.features.map { it.lowercase() }
        if (flags.any { it == "female" || it.endsWith("gender=female") || it.endsWith("gender:female") }) return VoiceGender.FEMALE
        if (flags.any { it == "male" || it.endsWith("gender=male") || it.endsWith("gender:male") }) return VoiceGender.MALE
        val tokens = voice.name.lowercase().split(Regex("[^a-z0-9]+"))
        if ("female" in tokens || "woman" in tokens) return VoiceGender.FEMALE
        if ("male" in tokens || "man" in tokens) return VoiceGender.MALE
        googleName.find(voice.name.lowercase())?.let { m -> googleCodes[m.groupValues[1]]?.let { return it } }
        return VoiceGender.UNKNOWN
    }

    /**
     * @param language "ur" or "en".
     * @param country preferred country ("PK", "US").
     * @param overrideName a voice the user chose for this language and gender.
     * @return null when no installed voice speaks [language].
     */
    fun choose(
        voices: Collection<VoiceInfo>,
        language: String,
        country: String,
        wanted: VoiceGender,
        overrideName: String?,
    ): VoiceChoice? {
        val candidates = voices.filter { it.installed && it.language == language.lowercase() }
        if (candidates.isEmpty()) return null

        if (!overrideName.isNullOrEmpty()) {
            candidates.firstOrNull { it.name == overrideName }?.let {
                return VoiceChoice(it.name, 1.0f, guessGender(it))
            }
        }

        val ranked = candidates.sortedWith(
            compareByDescending<VoiceInfo> { it.country == country.uppercase() }
                .thenBy { it.networkRequired }
                .thenByDescending { it.quality }
                .thenBy { it.name },
        )
        ranked.firstOrNull { guessGender(it) == wanted }?.let { return VoiceChoice(it.name, 1.0f, wanted) }

        val best = ranked.first()
        val gender = guessGender(best)
        return VoiceChoice(best.name, pitchFor(wanted, gender), gender)
    }

    /**
     * Pitch to make a voice of [actual] gender sound like [wanted]. Unknown
     * voices are treated as female, which most default voices are.
     */
    fun pitchFor(wanted: VoiceGender, actual: VoiceGender): Float = when {
        wanted == VoiceGender.MALE && actual != VoiceGender.MALE -> MALE_PITCH
        wanted == VoiceGender.FEMALE && actual == VoiceGender.MALE -> FEMALE_PITCH
        else -> 1.0f
    }
}
