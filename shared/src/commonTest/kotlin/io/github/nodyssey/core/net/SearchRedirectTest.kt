package io.github.nodyssey.core.net

import io.github.nodyssey.core.NodeSeekSite
import io.github.plaza.core.AppDispatchers
import io.github.plaza.core.net.RecordingTransport
import io.github.plaza.core.net.SiteError
import io.github.plaza.core.net.SiteException
import io.github.plaza.core.net.SiteHtmlClient
import io.github.plaza.core.net.httpResponse
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class SearchRedirectTest {
    private val search = "/search?q=vps&sortBy=postTime"
    private val google = "https://www.google.com/search?q=vps"

    private suspend fun failure(path: String, finalUrl: String, status: Int = 200): SiteError {
        val transport = RecordingTransport(httpResponse("<title>Google Search</title>", code = status, url = finalUrl))
        val client = SiteHtmlClient(transport, AppDispatchers(Dispatchers.Unconfined, Dispatchers.Unconfined), NodeSeekSite.CONFIG)
        return assertFailsWith<SiteException> { client.getHtml(path) }.error
    }

    @Test
    fun guestSearchRedirectRequiresLogin() = runTest {
        assertEquals(SiteError.LoginRequired, failure(search, google))
    }

    @Test
    fun unrelatedPagesAndThrottlingKeepTheirOwnErrors() = runTest {
        assertEquals(SiteError.Unparsable, failure("/", google))
        assertEquals(SiteError.Unparsable, failure(search, NodeSeekSite.CONFIG.baseUrl + search))
        assertEquals(SiteError.Unparsable, failure(search, "https://www.google.com.example.org/search?q=vps"))
        assertEquals(SiteError.RateLimited, failure(search, google, 429))
    }
}
