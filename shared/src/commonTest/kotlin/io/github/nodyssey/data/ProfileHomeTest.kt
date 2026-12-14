package io.github.nodyssey.data

import io.github.nodyssey.core.NodeSeekSite
import io.github.nodyssey.core.net.JsonSource
import io.github.nodyssey.data.local.ProfileDao
import io.github.nodyssey.data.local.SelfProfileEntity
import io.github.plaza.core.AppClock
import io.github.plaza.core.AppDispatchers
import io.github.plaza.core.net.HttpRequest
import io.github.plaza.core.net.HttpResponse
import io.github.plaza.core.net.HttpTransport
import io.github.plaza.core.net.SiteError
import io.github.plaza.core.net.SiteException
import io.github.plaza.core.net.SiteHtmlClient
import io.github.plaza.core.net.UploadProgress
import kotlin.io.encoding.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runTest

class ProfileHomeTest {
    private val home = NodeSeekSite.BASE_URL + "/"

    private fun page(json: String): String {
        val encoded = Base64.encode(json.encodeToByteArray())
        return """<script id="temp-script" type="text/template">$encoded</script>"""
    }

    private suspend fun failure(
        body: String,
        url: String = home,
        signedIn: Boolean = true,
        status: Int = 200,
        headers: Map<String, String> = emptyMap(),
    ): SiteError {
        val transport = object : HttpTransport {
            override suspend fun execute(request: HttpRequest, onUploadProgress: UploadProgress?) =
                HttpResponse(status, url, headers, body)
        }
        var lookups = 0
        val repository = NetworkProfileRepository(
            htmlSource = SiteHtmlClient(transport, AppDispatchers(), NodeSeekSite.CONFIG),
            jsonSource = object : JsonSource {
                override suspend fun getJson(path: String, referer: String): String {
                    lookups++
                    return "{}"
                }
            },
            profileDao = object : ProfileDao {
                override fun observe(sessionFingerprint: Int) = flowOf<SelfProfileEntity?>(null)
                override suspend fun find(sessionFingerprint: Int): SelfProfileEntity? = null
                override suspend fun upsert(profile: SelfProfileEntity) = error("unexpected write")
                override suspend fun deleteAll() = error("unexpected delete")
            },
            currentSessionFingerprint = { 7 },
            isSignedIn = { signedIn },
            clock = AppClock { 0L },
        )
        val thrown = assertFailsWith<SiteException> { repository.profile(refresh = true) }
        assertEquals(0, lookups)
        assertNull(repository.selfUid.value)
        return thrown.error
    }

    @Test
    fun anonymousConfig() = runTest {
        for (user in listOf("null", "{}")) {
            val html = page("""{"user":$user,"allCategory":[]}""")
            assertEquals(SiteError.SessionUnrecognised, failure(html))
            assertEquals(SiteError.LoginRequired, failure(html, signedIn = false))
        }
    }

    @Test
    fun loginRedirect() = runTest {
        assertEquals(SiteError.SessionUnrecognised, failure("<form></form>", home + "signIn.html?next=/"))
        assertEquals(SiteError.Unparsable, failure("<form></form>", "https://example.org/signIn.html"))
    }

    @Test
    fun invalidConfig() = runTest {
        assertEquals(SiteError.Unparsable, failure(page("{")))
        assertEquals(SiteError.Unparsable, failure(page("""{"user":{"other":1}}""")))
        assertEquals(SiteError.Unparsable, failure("""<script id="temp-script">!</script>"""))
    }

    @Test
    fun challenge() = runTest {
        val expected = SiteError.Cloudflare(home)
        assertEquals(expected, failure("<title>Just a moment...</title>", status = 403))
        assertEquals(expected, failure("<script>window._cf_chl_opt={}</script>"))
        assertEquals(expected, failure("", status = 403, headers = mapOf("Cf-Mitigated" to "challenge")))
    }
}
