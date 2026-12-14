@file:OptIn(ExperimentalMaterial3Api::class)

package tech.offhours.noctis.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.random.Random

val CardShape = RoundedCornerShape(20.dp)
val PillShape = RoundedCornerShape(50)
val Margin = 20.dp

@Composable
fun Txt(text: String, style: TextStyle = T.Body, color: Color = P.primary, modifier: Modifier = Modifier, maxLines: Int = Int.MAX_VALUE,
        align: androidx.compose.ui.text.style.TextAlign? = null) =
    Text(text, modifier, color = color, style = style, maxLines = maxLines, textAlign = align)

@Composable
fun Haptic(): (HapticFeedbackType) -> Unit { val h = LocalHapticFeedback.current; return { h.performHapticFeedback(it) } }

// ---------------------------------------------------------------- pages and sections

/** A tab's page: a big title under the top bar, then the content, scrolling together. */
@Composable
fun TabPage(title: String, avatar: @Composable () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().background(P.page).verticalScroll(rememberScrollState()).statusBarsPadding()) {
        Row(Modifier.fillMaxWidth().padding(start = Margin, end = 12.dp, top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Txt("offhours", T.Mark, P.primary)
            Spacer(Modifier.weight(1f))
            avatar()
        }
        Txt(title, T.Display, P.primary, Modifier.padding(horizontal = Margin, vertical = 6.dp).semantics { heading() })
        Column(Modifier.padding(horizontal = Margin).padding(top = 8.dp, bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(28.dp), content = content)
    }
}

/** A page pushed inside a tab: a back arrow, a title, content. */
@Composable
fun SubPage(title: String, onBack: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().background(P.page).verticalScroll(rememberScrollState()).statusBarsPadding()) {
        Row(Modifier.fillMaxWidth().padding(start = 4.dp, top = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            IconTap(Glyphs.Back, "Back", onBack)
        }
        Txt(title, T.Display, P.primary, Modifier.padding(horizontal = Margin, vertical = 4.dp).semantics { heading() })
        Column(Modifier.padding(horizontal = Margin).padding(top = 8.dp, bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(28.dp), content = content)
    }
}

@Composable
fun IconTap(icon: ImageVector, label: String, onClick: () -> Unit, tint: Color = P.primary, modifier: Modifier = Modifier) {
    Box(modifier.size(48.dp).clip(CircleShape).clickable(role = Role.Button, onClick = onClick), contentAlignment = Alignment.Center) {
        Glyph(icon, tint = tint, label = label)
    }
}

@Composable
fun Avatar(name: String, onClick: () -> Unit) {
    val letter = name.trim().firstOrNull()?.uppercase() ?: ""
    Box(Modifier.size(48.dp).clickable(role = Role.Button, onClickLabel = "Open profile", onClick = onClick), contentAlignment = Alignment.Center) {
        Box(Modifier.size(38.dp).clip(CircleShape).background(P.fill), contentAlignment = Alignment.Center) {
            if (letter.isEmpty()) Glyph(Glyphs.Person, tint = P.secondary, size = 20.dp, label = "Profile")
            else Txt(letter, T.Headline, P.primary)
        }
    }
}

@Composable
fun LabeledSection(title: String, detail: String? = null, trailing: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 2.dp), verticalAlignment = Alignment.Bottom) {
                Txt(title, T.Section, P.primary, Modifier.weight(1f, fill = false).semantics { heading() })
                if (trailing != null) { Spacer(Modifier.weight(1f)); Txt(trailing, T.Small, P.secondary) }
            }
            if (detail != null) Txt(detail, T.Footnote, P.secondary, Modifier.padding(horizontal = 2.dp))
        }
        content()
    }
}

@Composable
fun Tile(modifier: Modifier = Modifier, padding: Dp = 18.dp, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    val m = modifier.fillMaxWidth().clip(CardShape).background(P.card).border(0.5.dp, P.hair, CardShape)
    Column(if (onClick != null) m.clickable(role = Role.Button, onClick = onClick).padding(padding) else m.padding(padding), content = content)
}

@Composable fun Hairline(start: Dp = 18.dp) = Box(Modifier.fillMaxWidth().padding(start = start).height(0.5.dp).background(P.hair))

@Composable
fun Footnote(text: String, modifier: Modifier = Modifier) = Txt(text, T.Footnote, P.secondary, modifier.padding(horizontal = 2.dp))

@Composable
fun Chevron() = Glyph(Glyphs.Chevron, tint = P.tertiary, size = 18.dp)

/** One row: an icon in amber, a title, a line under it, something on the right. */
@Composable
fun RowItem(glyph: ImageVector? = null, title: String, detail: String? = null, onClick: (() -> Unit)? = null,
            titleColor: Color = P.primary, trailing: @Composable (() -> Unit)? = null) {
    val m = Modifier.fillMaxWidth().heightIn(min = 56.dp)
    Row(if (onClick != null) m.clickable(role = Role.Button, onClick = onClick) else m,
        verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f).padding(horizontal = 18.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            if (glyph != null) Glyph(glyph, tint = P.accent, size = 24.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Txt(title, T.Label, titleColor)
                if (detail != null) Txt(detail, T.Small, P.secondary)
            }
        }
        if (trailing != null) Box(Modifier.padding(end = 16.dp)) { trailing() }
    }
}

// ---------------------------------------------------------------- buttons

enum class Kind { Primary, Secondary, Destructive, Quiet }

@Composable
fun PillButton(title: String, onClick: () -> Unit, modifier: Modifier = Modifier, kind: Kind = Kind.Primary, busy: Boolean = false,
               icon: ImageVector? = null, enabled: Boolean = true, onNight: Boolean = false) {
    val (bg, fg) = when (kind) {
        Kind.Primary -> (if (onNight) Night.Lamp else P.accent) to (if (onNight) Night.Black else P.onAccent)
        Kind.Secondary -> (if (onNight) Color(0x2EFFFFFF) else P.fill) to (if (onNight) Night.Text else P.primary)
        Kind.Destructive -> P.fill to P.error
        Kind.Quiet -> Color.Transparent to (if (onNight) Night.Muted else P.secondary)
    }
    Box(modifier.fillMaxWidth().heightIn(min = 54.dp).clip(PillShape).background(bg).alpha(if (enabled) 1f else 0.45f)
        .clickable(enabled = enabled && !busy, role = Role.Button, onClick = onClick).padding(horizontal = 22.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center) {
        if (busy) EyesLoader(width = 44.dp, color = fg)
        else Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            if (icon != null) Glyph(icon, tint = fg, size = 20.dp)
            Txt(title, T.Button, fg, align = androidx.compose.ui.text.style.TextAlign.Center)
        }
    }
}

@Composable
fun SmallPill(title: String, onClick: () -> Unit, modifier: Modifier = Modifier, busy: Boolean = false, icon: ImageVector? = null,
              kind: Kind = Kind.Secondary) {
    val fg = if (kind == Kind.Destructive) P.error else P.primary
    Box(modifier.heightIn(min = 44.dp).clip(PillShape).background(P.fill).clickable(enabled = !busy, role = Role.Button, onClick = onClick)
        .padding(horizontal = 18.dp, vertical = 8.dp), contentAlignment = Alignment.Center) {
        if (busy) EyesLoader(width = 36.dp)
        else Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            if (icon != null) Glyph(icon, tint = fg, size = 18.dp)
            Txt(title, T.Label, fg)
        }
    }
}

enum class NoticeKind { Info, Error, Good }

@Composable
fun Notice(text: String, kind: NoticeKind = NoticeKind.Info, modifier: Modifier = Modifier) {
    val color = when (kind) { NoticeKind.Error -> P.error; NoticeKind.Good -> P.ok; else -> P.secondary }
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(color.copy(alpha = 0.12f)).padding(14.dp)
        .semantics { liveRegion = LiveRegionMode.Polite }, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Glyph(if (kind == NoticeKind.Good) Glyphs.Check else Glyphs.Info, tint = color, size = 20.dp)
        Txt(text, T.Small, P.primary, Modifier.weight(1f))
    }
}

// ---------------------------------------------------------------- inputs

@Composable
fun NoctisField(title: String, value: String, onChange: (String) -> Unit, modifier: Modifier = Modifier, prompt: String = "",
                keyboard: KeyboardType = KeyboardType.Text, caps: KeyboardCapitalization = KeyboardCapitalization.None,
                ime: ImeAction = ImeAction.Next, onDone: (() -> Unit)? = null, password: Boolean = false, minLines: Int = 1,
                singleLine: Boolean = true, supporting: String? = null, error: Boolean = false, trailing: @Composable (() -> Unit)? = null) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Txt(title, T.Label, P.primary, Modifier.padding(horizontal = 2.dp))
        OutlinedTextField(
            value = value, onValueChange = onChange, modifier = Modifier.fillMaxWidth(), singleLine = singleLine, minLines = minLines,
            placeholder = { Txt(prompt, T.Body, P.tertiary) }, textStyle = T.Body.copy(color = P.primary), shape = RoundedCornerShape(14.dp),
            isError = error, trailingIcon = trailing,
            visualTransformation = if (password) PasswordVisualTransformation() else VisualTransformation.None,
            keyboardOptions = KeyboardOptions(keyboardType = keyboard, capitalization = caps, imeAction = ime),
            keyboardActions = KeyboardActions(onDone = { onDone?.invoke() }, onNext = { }, onGo = { onDone?.invoke() }),
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = P.accent, unfocusedBorderColor = P.hair, errorBorderColor = P.error, cursorColor = P.accent,
                focusedContainerColor = P.card, unfocusedContainerColor = P.card, errorContainerColor = P.card))
        if (supporting != null) Txt(supporting, T.Footnote, if (error) P.error else P.secondary, Modifier.padding(horizontal = 2.dp))
    }
}

@Composable
fun Segmented(items: List<String>, selected: Int, onSelect: (Int) -> Unit, title: String, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(P.fill).padding(3.dp).selectableGroup()
        .semantics { contentDescription = title }, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        items.forEachIndexed { i, label ->
            val on = i == selected
            Box(Modifier.weight(1f).heightIn(min = 44.dp).clip(RoundedCornerShape(11.dp)).background(if (on) P.card else Color.Transparent)
                .selectable(selected = on, role = Role.RadioButton, onClick = { onSelect(i) }).padding(horizontal = 4.dp),
                contentAlignment = Alignment.Center) {
                Txt(label, T.Small.copy(fontWeight = if (on) androidx.compose.ui.text.font.FontWeight.SemiBold else androidx.compose.ui.text.font.FontWeight.Normal),
                    if (on) P.primary else P.secondary, align = androidx.compose.ui.text.style.TextAlign.Center)
            }
        }
    }
}

@Composable
fun NoctisSwitch(checked: Boolean, onChange: (Boolean) -> Unit, label: String) {
    Switch(checked = checked, onCheckedChange = onChange, modifier = Modifier.semantics { contentDescription = label },
        colors = SwitchDefaults.colors(checkedTrackColor = P.accent, checkedThumbColor = P.onAccent, uncheckedTrackColor = P.fill,
            uncheckedThumbColor = P.tertiary, uncheckedBorderColor = P.tertiary))
}

// ---------------------------------------------------------------- sheets

/** A sheet: a large title and a close button, the content scrolling, and a bar of buttons at the bottom. */
@Composable
fun SheetPage(title: String, onClose: () -> Unit, detail: String? = null, bar: (@Composable ColumnScope.() -> Unit)? = null,
              content: @Composable ColumnScope.() -> Unit) {
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(onDismissRequest = onClose, sheetState = state, containerColor = P.page, contentColor = P.primary,
        dragHandle = { Box(Modifier.padding(top = 10.dp, bottom = 4.dp).size(36.dp, 4.dp).clip(PillShape).background(P.hair)) },
        contentWindowInsets = { androidx.compose.foundation.layout.WindowInsets(0) }) {
        Column(Modifier.fillMaxHeight(0.94f).imePadding()) {
            Row(Modifier.fillMaxWidth().padding(start = Margin, end = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Txt(title, T.Hero, P.primary, Modifier.weight(1f).semantics { heading() })
                IconTap(Glyphs.Close, "Close", onClose)
            }
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = Margin).padding(top = 6.dp, bottom = 20.dp),
                verticalArrangement = Arrangement.spacedBy(24.dp)) {
                if (detail != null) Txt(detail, T.Body, P.secondary)
                content()
            }
            if (bar != null) Column(Modifier.fillMaxWidth().background(P.page).padding(horizontal = Margin, vertical = 12.dp).navigationBarsPadding(),
                verticalArrangement = Arrangement.spacedBy(10.dp), content = bar)
            else Spacer(Modifier.navigationBarsPadding())
        }
    }
}

// ---------------------------------------------------------------- the night window

/** The one decorated thing: a dark sky card that follows the real time of day (stars fade by day) and stays dark in Light mode. */
@Composable
fun NightWindow(modifier: Modifier = Modifier, hour: Float = 22f, content: @Composable BoxScope.() -> Unit) {
    val day = remember(hour) { dayness(hour) }
    val top = lerp(Night.Top, Color(0xFF4A6FA5), day)
    val mid = lerp(Night.Mid, Color(0xFF86A8D0), day)
    val bottom = lerp(Night.Bottom, Color(0xFFE6C9A8), day)
    val stars = remember { val r = Random(11); List(70) { Triple(r.nextFloat(), r.nextFloat() * 0.8f, r.nextFloat()) } }
    val twinkle by rememberInfiniteTransition(label = "twinkle").animateFloat(0.55f, 1f, infiniteRepeatable(tween(3200, easing = LinearEasing), RepeatMode.Reverse), label = "t")
    Box(modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Brush.verticalGradient(listOf(top, mid, bottom)))) {
        Canvas(Modifier.matchParentSize()) {
            val alpha = (1f - day)
            stars.forEach { (x, y, k) ->
                val a = alpha * (0.25f + 0.6f * k) * (if (k > 0.55f) twinkle else 1f)
                drawCircle(Color.White.copy(alpha = a), radius = 0.8f + 1.6f * k, center = Offset(x * size.width, y * size.height))
            }
        }
        content()
    }
}


private fun lerp(a: Color, b: Color, t: Float) = androidx.compose.ui.graphics.lerp(a, b, t.coerceIn(0f, 1f))

/** 0 at night, 1 in full day: a smooth step around sunrise (6 to 8) and sunset (17 to 19). */
fun dayness(hour: Float): Float {
    fun step(x: Float, a: Float, b: Float) = ((x - a) / (b - a)).coerceIn(0f, 1f)
    return when {
        hour < 12f -> step(hour, 6f, 8f)
        else -> 1f - step(hour, 17f, 19f)
    } * 0.85f
}

/** Hold to confirm: the bar fills while the finger stays down. A tap does nothing, but TalkBack's own action does it. */
@Composable
fun HoldButton(title: String, hint: String, onDone: () -> Unit, seconds: Float = 1.2f, modifier: Modifier = Modifier) {
    val progress = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()
    val haptic = Haptic()
    var fired by remember { mutableStateOf(false) }
    Box(modifier.fillMaxWidth().heightIn(min = 60.dp).clip(PillShape).background(Color(0x1FFFFFFF)).pointerInput(Unit) {
        awaitEachGesture {
            awaitFirstDown()
            fired = false
            val job = scope.launch {
                progress.animateTo(1f, tween((seconds * 1000).toInt(), easing = LinearEasing))
                fired = true
                haptic(HapticFeedbackType.LongPress)
                onDone()
            }
            waitForUpOrCancellation()
            if (!fired) { job.cancel(); scope.launch { progress.animateTo(0f, tween(200)) } }
        }
    }.semantics(mergeDescendants = true) { contentDescription = "$title. $hint"; role = Role.Button; onClick(label = hint) { onDone(); true } },
        contentAlignment = Alignment.Center) {
        Box(Modifier.fillMaxHeight().fillMaxWidth(progress.value).background(Night.Lamp.copy(alpha = 0.5f)).align(Alignment.CenterStart))
        Txt(title, T.Button, Night.Text, Modifier.padding(horizontal = 22.dp, vertical = 14.dp), align = androidx.compose.ui.text.style.TextAlign.Center)
    }
}

/** A short line that fades by itself, above the tab bar. */
@Composable
fun Toast(text: String?, modifier: Modifier = Modifier) {
    AnimatedVisibility(visible = text != null, modifier = modifier, enter = fadeIn(tween(160)) + slideInVertically { it / 2 },
        exit = fadeOut(tween(200)) + slideOutVertically { it / 2 }) {
        Box(Modifier.padding(horizontal = 24.dp, vertical = 12.dp).clip(RoundedCornerShape(16.dp))
            .background(if (P.dark) Color(0xFFF1EBE2) else Color(0xFF2A2420)).padding(horizontal = 18.dp, vertical = 12.dp)
            .semantics { liveRegion = LiveRegionMode.Polite }) {
            Txt(text ?: "", T.Small, if (P.dark) Color(0xFF1B1714) else Color(0xFFF5F2EC))
        }
    }
}
