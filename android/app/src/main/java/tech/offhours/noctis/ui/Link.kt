package tech.offhours.noctis.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import tech.offhours.noctis.AppModel
import tech.offhours.noctis.Pairing
import tech.offhours.noctis.Ui
import tech.offhours.noctis.data.Pairing as PairingRules

/** Six boxes for the code NOCTIS reads out, over one real text field so paste, autofill and TalkBack all work. */
@Composable
fun CodeInput(code: String, onChange: (String) -> Unit, onDone: () -> Unit, modifier: Modifier = Modifier, error: Boolean = false) {
    val focus = remember { FocusRequester() }
    BasicTextField(
        value = code, onValueChange = { v -> onChange(v.filter { it.isDigit() }.take(6)) },
        modifier = modifier.fillMaxWidth().focusRequester(focus).semantics { contentDescription = "Six-digit code from NOCTIS" },
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword, imeAction = ImeAction.Done),
        keyboardActions = KeyboardActions(onDone = { onDone() }), singleLine = true,
        textStyle = TextStyle(color = Color.Transparent), cursorBrush = SolidColor(Color.Transparent),
        decorationBox = { inner ->
            Box(Modifier.fillMaxWidth()) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                for (i in 0 until 6) {
                    val on = i == code.length.coerceAtMost(5)
                    Box(Modifier.weight(1f).heightIn(min = 64.dp).clip(RoundedCornerShape(14.dp)).background(P.card)
                        .border(if (on) 2.dp else 0.5.dp, if (error) P.error else if (on) P.accent else P.hair, RoundedCornerShape(14.dp)),
                        contentAlignment = Alignment.Center) {
                        Txt(code.getOrNull(i)?.toString() ?: "", T.Title.copy(fontSize = androidx.compose.ui.unit.TextUnit(28f, androidx.compose.ui.unit.TextUnitType.Sp)), P.primary)
                    }
                }
            }
            Box(Modifier.matchParentSize().alpha(0.01f)) { inner() }
            }
        })
}

/** How to link NOCTIS: the two steps, the six boxes, the button. Used in setup and in the NOCTIS tab. */
@Composable
fun LinkPanel(ui: Ui, m: AppModel, onLinked: () -> Unit) {
    val actions = LocalActions.current
    var code by remember { mutableStateOf("") }
    var local by remember { mutableStateOf<String?>(null) }
    val working = ui.pairing == Pairing.Working
    val failure = (ui.pairing as? Pairing.Failed)?.text ?: local

    fun submit() {
        local = null
        m.dismissPairingError()
        val normalized = PairingRules.normalize(code)
        if (normalized == null) { local = "The code has six digits."; return }
        actions.consentThen { m.pair(normalized) }
    }

    Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
        if (ui.linked) {
            Txt("Linked to ${ui.boardName}.", T.Hero, P.primary)
            Txt("This phone can change NOCTIS’s settings. You can unlink it any time in the NOCTIS tab.", T.Body, P.secondary)
            PillButton("Continue", onLinked)
        } else {
            Txt("Link your NOCTIS.", T.Hero, P.primary)
            Tile(padding = 0.dp) {
                Step(1, "Hold NOCTIS’s face and say “Link my phone.”", "It listens while you hold it.")
                Hairline(64.dp)
                Step(2, "NOCTIS reads out a six-digit code.", "Type it here. It works for 10 minutes.")
            }
            CodeInput(code, { code = it; if (local != null) local = null; m.dismissPairingError() }, ::submit, error = failure != null)
            failure?.let { Notice(it, NoticeKind.Error) }
            PillButton("Link NOCTIS", ::submit, busy = working, enabled = code.length == 6)
            Txt("You’ll be asked to agree to sharing before anything is sent.", T.Footnote, P.secondary)
            SmallPill("Look around with sample data", actions.preview)
        }
    }
}

@Composable
private fun Step(n: Int, title: String, detail: String) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp, vertical = 14.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Box(Modifier.size(30.dp).clip(CircleShape).background(P.accent.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) { Txt("$n", T.Label, P.accent) }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) { Txt(title, T.Label, P.primary); Txt(detail, T.Small, P.secondary) }
    }
}
