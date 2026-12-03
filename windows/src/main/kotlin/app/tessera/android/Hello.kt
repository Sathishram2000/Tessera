package app.tessera.android

import com.sun.jna.platform.win32.Advapi32
import com.sun.jna.platform.win32.Kernel32
import com.sun.jna.platform.win32.WinBase
import com.sun.jna.platform.win32.WinNT
import java.util.concurrent.TimeUnit

/** How the app gets unlocked on this PC. */
enum class Unlock { Verified, Cancelled, NoHello }

/**
 * Windows Hello (fingerprint, face or Hello PIN) through the system's own verification dialog.
 * Desktop Java can't call WinRT directly, so it runs PowerShell's built-in WinRT bridge.
 */
object Hello {
    private const val SCRIPT = """
Add-Type -AssemblyName System.Runtime.WindowsRuntime
${'$'}asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { ${'$'}_.Name -eq 'AsTask' -and ${'$'}_.GetParameters().Count -eq 1 -and ${'$'}_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
[Windows.Security.Credentials.UI.UserConsentVerifier,Windows.Security.Credentials.UI,ContentType=WindowsRuntime] | Out-Null
function Await(${'$'}op, ${'$'}t) { ${'$'}task = ${'$'}asTask.MakeGenericMethod(${'$'}t).Invoke(${'$'}null, @(${'$'}op)); ${'$'}task.Wait(-1) | Out-Null; ${'$'}task.Result }
${'$'}a = Await ([Windows.Security.Credentials.UI.UserConsentVerifier]::CheckAvailabilityAsync()) ([Windows.Security.Credentials.UI.UserConsentVerifierAvailability])
if (${'$'}a -ne 'Available') { Write-Output "NoHello"; exit }
Await ([Windows.Security.Credentials.UI.UserConsentVerifier]::RequestVerificationAsync('Unlock your Tessera vault')) ([Windows.Security.Credentials.UI.UserConsentVerificationResult])
"""

    fun verify(): Unlock {
        if (!isWindows) return Unlock.Verified   // only Windows has Hello; elsewhere this build is for trying the UI
        return try {
            val p = ProcessBuilder("powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", SCRIPT)
                .redirectErrorStream(true).start()
            val out = p.inputStream.bufferedReader().readText().trim()
            p.waitFor(5, TimeUnit.MINUTES)
            when {
                out.endsWith("Verified") -> Unlock.Verified
                out.contains("NoHello") || out.endsWith("DeviceNotPresent") || out.endsWith("NotConfiguredForUser") || out.endsWith("DisabledByPolicy") -> Unlock.NoHello
                else -> Unlock.Cancelled
            }
        } catch (e: Exception) { Unlock.NoHello }
    }

    /** No Windows Hello: check the Windows account password instead. */
    fun checkPassword(password: String): Boolean {
        if (!isWindows) return password.isNotEmpty()
        val user = System.getenv("USERNAME") ?: return false
        val domain = System.getenv("USERDOMAIN") ?: "."
        val token = WinNT.HANDLEByReference()
        val ok = Advapi32.INSTANCE.LogonUser(user, domain, password, WinBase.LOGON32_LOGON_INTERACTIVE, WinBase.LOGON32_PROVIDER_DEFAULT, token)
        if (ok) Kernel32.INSTANCE.CloseHandle(token.value)
        return ok
    }
}
