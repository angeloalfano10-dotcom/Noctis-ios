package tech.offhours.noctis.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.clickable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.height
import androidx.compose.ui.draw.clip
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import tech.offhours.noctis.AppModel
import tech.offhours.noctis.R
import tech.offhours.noctis.Ui
import tech.offhours.noctis.data.Account
import tech.offhours.noctis.data.Cancelled
import tech.offhours.noctis.data.Person
import java.time.Instant
import kotlin.random.Random

/** The night sky behind the welcome screen, setup and sleep: a gradient with a field of stars. */
@Composable
fun NightBackdrop(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val stars = remember { val r = Random(5); List(110) { Triple(r.nextFloat(), r.nextFloat(), r.nextFloat()) } }
    Box(modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Night.Top, Night.Mid, Night.Bottom)))) {
        Canvas(Modifier.fillMaxSize()) {
            stars.forEach { (x, y, k) -> drawCircle(Color.White.copy(alpha = 0.2f + 0.55f * k), radius = 0.8f + 1.7f * k, center = Offset(x * size.width, y * size.height)) }
        }
        content()
    }
}

/** Runs [content] in the dark palette, whatever the phone is set to. */
@Composable
fun ForceDark(content: @Composable () -> Unit) = NoctisTheme(dark = true, content = content)

@Composable
fun WelcomeScreen(ui: Ui, m: AppModel) = ForceDark {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var email by remember { mutableStateOf(false) }
    val now = remember { m.clockNow() }
    val room = androidx.compose.ui.platform.LocalConfiguration.current.screenHeightDp

    NightBackdrop {
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().verticalScroll(rememberScrollState())
            .padding(horizontal = Margin, vertical = 16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Spacer(Modifier.height((room * 0.07f).dp))
            NoctisDevice(Modifier.widthIn(max = 240.dp).fillMaxWidth(0.62f), bloom = 0.7f)
            Spacer(Modifier.height((room * 0.08f).dp))
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    EyeDots(Color.White, 7.dp)
                    Txt(Words.nowLine(now), T.Small, Night.Muted)
                }
                Txt("Own your off hours.", T.Display, Night.Text, Modifier.semantics { heading() })
                Txt("Set up NOCTIS, choose how it talks to you, connect your calendar, and see how you really sleep.", T.Body, Night.Muted)
            }
            Spacer(Modifier.height((room * 0.06f).dp))
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                error?.let { Notice(it, NoticeKind.Error) }
                GoogleButton(busy) {
                    val activity = ctx.findActivity() ?: return@GoogleButton
                    error = null
                    busy = true
                    scope.launch {
                        try { m.signInWithGoogle(activity) }
                        catch (e: Cancelled) { }
                        catch (e: CancellationException) { throw e }
                        catch (e: Exception) { error = Account.explain(e) }
                        finally { busy = false }
                    }
                }
                PillButton("Continue with email", { error = null; email = true }, kind = Kind.Secondary, icon = Glyphs.Mail, enabled = !busy, onNight = true)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { PillButton("Use without an account", { m.continueAsGuest() }, kind = Kind.Quiet, enabled = !busy, onNight = true) }
                    Box(Modifier.width(120.dp)) { PillButton("Privacy", { LocalActionsOpen(ctx, Legal.PRIVACY) }, kind = Kind.Quiet, onNight = true) }
                }
            }
        }
        if (email) EmailSheet(m, onClose = { email = false })
    }
}

private fun LocalActionsOpen(ctx: android.content.Context, url: String) = openUrl(ctx, url)

object Legal {
    const val PRIVACY = "https://offhours.tech/privacy"
    const val CONTACT = "mailto:hello@offhours.tech"
    const val SITE = "https://offhours.tech"
}

/** Google's own sign-in button, as its branding guidelines draw it: a white pill, the four-colour G, dark text. */
@Composable
fun GoogleButton(busy: Boolean, onClick: () -> Unit) {
    Box(Modifier.fillMaxWidth().heightIn(min = 54.dp).clip(PillShape).background(Color.White)
        .clickable(enabled = !busy, role = Role.Button, onClickLabel = "Sign in with Google", onClick = onClick).padding(horizontal = 22.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center) {
        if (busy) EyesLoader(width = 44.dp, color = Color(0xFF3C4043))
        else Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Image(painterResource(R.drawable.ic_google), null, Modifier.size(20.dp))
            Txt("Continue with Google", T.Button, Color(0xFF1F1F1F))
        }
    }
}

/** Sign in, create an account, or reset a password: all by email, through Firebase. */
@Composable
fun EmailSheet(m: AppModel, onClose: () -> Unit) {
    var mode by remember { mutableStateOf(0) }            // 0 sign in, 1 create, 2 reset
    var name by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var sent by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    fun go() {
        if (busy) return
        error = null
        if (email.isBlank() || (mode != 2 && password.length < 8) || (mode == 1 && name.isBlank())) {
            error = when {
                mode == 1 && name.isBlank() -> "Tell us what to call you."
                email.isBlank() -> "Enter your email address."
                else -> "Use a password with at least 8 characters."
            }
            return
        }
        busy = true
        scope.launch {
            try {
                when (mode) {
                    0 -> { m.signIn(email, password); onClose() }
                    1 -> { m.createAccount(name, email, password); onClose() }
                    else -> { m.account.resetPassword(email); sent = true }
                }
            } catch (e: CancellationException) { throw e }
            catch (e: Exception) { error = Account.explain(e) }
            finally { busy = false }
        }
    }

    SheetPage(title = when (mode) { 0 -> "Sign in"; 1 -> "Create account"; else -> "Reset password" }, onClose = onClose,
        detail = if (mode == 2) "We email you a link to choose a new password." else null,
        bar = {
            PillButton(when (mode) { 0 -> "Sign in"; 1 -> "Create account"; else -> "Send the link" }, ::go, busy = busy)
            if (mode == 0) { PillButton("Create an account", { mode = 1; error = null }, kind = Kind.Quiet) }
            else PillButton("I have an account", { mode = 0; error = null; sent = false }, kind = Kind.Quiet)
        }) {
        error?.let { Notice(it, NoticeKind.Error) }
        if (sent) Notice("If there is an account for that email, the link is on its way.", NoticeKind.Good)
        if (mode == 1) NoctisField("What should NOCTIS call you?", name, { name = it }, prompt = "Your first name", caps = KeyboardCapitalization.Words)
        NoctisField("Email", email, { email = it }, prompt = "you@example.com", keyboard = KeyboardType.Email,
            ime = if (mode == 2) ImeAction.Done else ImeAction.Next, onDone = if (mode == 2) ::go else null)
        if (mode != 2) NoctisField("Password", password, { password = it }, prompt = "At least 8 characters", password = true,
            keyboard = KeyboardType.Password, ime = ImeAction.Done, onDone = ::go)
        if (mode == 0) SmallPill("Forgot your password?", { mode = 2; error = null })
    }
}
