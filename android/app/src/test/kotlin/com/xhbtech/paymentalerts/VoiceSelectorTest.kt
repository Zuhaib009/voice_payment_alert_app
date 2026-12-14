package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.speech.VoiceGender
import com.xhbtech.paymentalerts.speech.VoiceInfo
import com.xhbtech.paymentalerts.speech.VoiceSelector
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class VoiceSelectorTest {
    private fun v(
        name: String,
        tag: String = "ur-PK",
        quality: Int = 300,
        network: Boolean = false,
        installed: Boolean = true,
        features: Set<String> = emptySet(),
    ) = VoiceInfo(name, tag, quality, network, installed, features)

    @Test
    fun detectsGenderFromFeaturesNamesAndKnownCodes() {
        assertEquals(VoiceGender.MALE, VoiceSelector.guessGender(v("x1", features = setOf("gender=male"))))
        assertEquals(VoiceGender.FEMALE, VoiceSelector.guessGender(v("x1", features = setOf("female"))))
        assertEquals(VoiceGender.MALE, VoiceSelector.guessGender(v("ur_PK_male_1")))
        assertEquals(VoiceGender.FEMALE, VoiceSelector.guessGender(v("ur-pk-female-local")))
        assertEquals(VoiceGender.MALE, VoiceSelector.guessGender(v("en-us-x-iom-local", "en-US")))
        assertEquals(VoiceGender.FEMALE, VoiceSelector.guessGender(v("en-us-x-sfg-network", "en-US")))
        assertEquals(VoiceGender.UNKNOWN, VoiceSelector.guessGender(v("ur-pk-x-cfn-local")))
    }

    @Test
    fun picksRealVoiceOfRequestedGender() {
        val voices = listOf(v("ur-female", features = setOf("female")), v("ur-male", features = setOf("male")))
        val male = VoiceSelector.choose(voices, "ur", "PK", VoiceGender.MALE, null)!!
        assertEquals("ur-male", male.voiceName)
        assertEquals(1.0f, male.pitch)
        assertEquals("ur-female", VoiceSelector.choose(voices, "ur", "PK", VoiceGender.FEMALE, null)!!.voiceName)
    }

    @Test
    fun singleVoiceUsesPitchForMale() {
        val voices = listOf(v("ur-pk-x-cfn-local"))
        val male = VoiceSelector.choose(voices, "ur", "PK", VoiceGender.MALE, null)!!
        assertEquals("ur-pk-x-cfn-local", male.voiceName)
        assertEquals(VoiceSelector.MALE_PITCH, male.pitch)
        assertEquals(1.0f, VoiceSelector.choose(voices, "ur", "PK", VoiceGender.FEMALE, null)!!.pitch)
    }

    @Test
    fun onlyMaleVoiceIsRaisedForFemale() {
        val voices = listOf(v("ur-male", features = setOf("male")))
        assertEquals(VoiceSelector.FEMALE_PITCH, VoiceSelector.choose(voices, "ur", "PK", VoiceGender.FEMALE, null)!!.pitch)
    }

    @Test
    fun prefersCountryOfflineAndQuality() {
        val voices = listOf(
            v("ur-in", tag = "ur-IN", quality = 500),
            v("ur-net", network = true, quality = 500),
            v("ur-low", quality = 100),
            v("ur-high", quality = 400),
        )
        assertEquals("ur-high", VoiceSelector.choose(voices, "ur", "PK", VoiceGender.FEMALE, null)!!.voiceName)
    }

    @Test
    fun userChoiceWinsAndIsNotPitchShifted() {
        val voices = listOf(v("a"), v("b", features = setOf("male")))
        val choice = VoiceSelector.choose(voices, "ur", "PK", VoiceGender.MALE, "a")!!
        assertEquals("a", choice.voiceName)
        assertEquals(1.0f, choice.pitch)
    }

    @Test
    fun ignoresUninstalledAndOtherLanguages() {
        assertNull(VoiceSelector.choose(listOf(v("x", installed = false), v("en", tag = "en-US")), "ur", "PK", VoiceGender.MALE, null))
    }
}
