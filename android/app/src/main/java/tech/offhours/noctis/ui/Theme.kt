@file:OptIn(ExperimentalTextApi::class)

package tech.offhours.noctis.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import tech.offhours.noctis.R

/** The colours. One accent (amber), text with the contrast Google asks for, and a page that follows the phone's Light or Dark.
 *  The night window (a dark sky) stays dark in both. */
@Immutable
class Palette(
    val dark: Boolean,
    val page: Color,
    val card: Color,
    val primary: Color,
    val secondary: Color,
    val tertiary: Color,
    val accent: Color,
    val onAccent: Color,
    val hair: Color,
    val fill: Color,
    val error: Color,
    val ok: Color,
)

val LightPalette = Palette(
    dark = false, page = Color(0xFFF5F2EC), card = Color(0xFFFFFFFF), primary = Color(0xFF1B1714), secondary = Color(0xFF5C544C),
    tertiary = Color(0xFF766C63), accent = Color(0xFFB34A00), onAccent = Color(0xFFFFFFFF), hair = Color(0x1F1B1714),
    fill = Color(0xFFEAE5DC), error = Color(0xFFB3261E), ok = Color(0xFF2E7D4F))

val DarkPalette = Palette(
    dark = true, page = Color(0xFF0B0A0C), card = Color(0xFF17141B), primary = Color(0xFFF5F2EC), secondary = Color(0xFFB0A8A0),
    tertiary = Color(0xFF8F877F), accent = Color(0xFFFFB36B), onAccent = Color(0xFF140E0B), hair = Color(0x24F5EBE1),
    fill = Color(0xFF28232C), error = Color(0xFFFF8A80), ok = Color(0xFF9FD8A8))

val LocalPalette = staticCompositionLocalOf { DarkPalette }

/** The palette of the screen being drawn. */
val P: Palette @Composable @ReadOnlyComposable get() = LocalPalette.current

/** Always-dark colours, for the night window, the welcome screen and the night itself. */
object Night {
    val Top = Color(0xFF0B0F24)
    val Mid = Color(0xFF17163A)
    val Bottom = Color(0xFF241A3F)
    val Text = Color(0xFFF5F2EC)
    val Muted = Color(0xFFB9B3C9)
    val Lamp = Color(0xFFFFB36B)
    val Dawn = Color(0xFFFFD2A2)
    val Black = Color(0xFF0B0A0C)
}

@OptIn(ExperimentalTextApi::class)
private fun manrope(w: Int, weight: FontWeight) =
    Font(R.font.manrope, weight = weight, variationSettings = FontVariation.Settings(FontVariation.weight(w)))

/** Manrope, only for the "offhours" wordmark. Everything else is the system font. */
val Manrope = FontFamily(manrope(700, FontWeight.Bold), manrope(800, FontWeight.ExtraBold))

/** Text roles. System font, sizes in sp so they follow the phone's font size. */
object T {
    private val tnum = "tnum"
    val Big = TextStyle(fontWeight = FontWeight.SemiBold, fontSize = 40.sp, lineHeight = 46.sp, letterSpacing = (-0.02).em, fontFeatureSettings = tnum)
    val Hero = TextStyle(fontWeight = FontWeight.Bold, fontSize = 30.sp, lineHeight = 36.sp, letterSpacing = (-0.015).em)
    val Display = TextStyle(fontWeight = FontWeight.Bold, fontSize = 36.sp, lineHeight = 42.sp, letterSpacing = (-0.02).em)
    val Title = TextStyle(fontWeight = FontWeight.SemiBold, fontSize = 24.sp, lineHeight = 30.sp, fontFeatureSettings = tnum)
    val Section = TextStyle(fontWeight = FontWeight.SemiBold, fontSize = 20.sp, lineHeight = 26.sp)
    val Headline = TextStyle(fontWeight = FontWeight.SemiBold, fontSize = 17.sp, lineHeight = 23.sp)
    val Body = TextStyle(fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 23.sp)
    val Label = TextStyle(fontWeight = FontWeight.Medium, fontSize = 16.sp, lineHeight = 22.sp)
    val Small = TextStyle(fontWeight = FontWeight.Normal, fontSize = 14.sp, lineHeight = 20.sp, fontFeatureSettings = tnum)
    val Footnote = TextStyle(fontWeight = FontWeight.Normal, fontSize = 13.sp, lineHeight = 18.sp)
    val Button = TextStyle(fontWeight = FontWeight.SemiBold, fontSize = 16.sp, lineHeight = 20.sp)
    val Mark = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 19.sp, letterSpacing = (-0.035).em)
}

@Composable
fun NoctisTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val p = if (dark) DarkPalette else LightPalette
    val scheme = if (dark) darkColorScheme(
        primary = p.accent, onPrimary = p.onAccent, background = p.page, onBackground = p.primary, surface = p.card, onSurface = p.primary,
        surfaceVariant = p.fill, onSurfaceVariant = p.secondary, error = p.error, outline = p.hair, secondaryContainer = p.fill,
        onSecondaryContainer = p.primary, surfaceContainer = p.card, surfaceContainerHigh = p.card, surfaceContainerHighest = p.fill,
        surfaceContainerLow = p.page, surfaceContainerLowest = p.page, surfaceTint = Color.Transparent)
    else lightColorScheme(
        primary = p.accent, onPrimary = p.onAccent, background = p.page, onBackground = p.primary, surface = p.card, onSurface = p.primary,
        surfaceVariant = p.fill, onSurfaceVariant = p.secondary, error = p.error, outline = p.hair, secondaryContainer = p.fill,
        onSecondaryContainer = p.primary, surfaceContainer = p.card, surfaceContainerHigh = p.card, surfaceContainerHighest = p.fill,
        surfaceContainerLow = p.page, surfaceContainerLowest = p.page, surfaceTint = Color.Transparent)
    CompositionLocalProvider(LocalPalette provides p) {
        MaterialTheme(colorScheme = scheme, typography = Typography(), content = content)
    }
}
