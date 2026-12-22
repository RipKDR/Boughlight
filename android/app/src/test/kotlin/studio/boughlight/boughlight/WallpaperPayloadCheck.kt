package studio.boughlight.boughlight

import java.util.Base64

// Standalone JVM check: no Flutter build or Android runtime required.
fun main() {
    val exact = "{\"x\":\"" + "é".repeat((3 * 1024 * 1024 - 8) / 2) + "\"}"
    check(snapshotBytes(exact)?.decodeToString() == exact)
    check(snapshotBytes(exact + " ") == null)
    val png = Base64.getDecoder().decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=",
    )
    check(isPng(png))
    check(!isPng(png.copyOf(20)))
    check(!isPng(png.copyOf(png.size - 1)))
    png[0] = 0
    check(!isPng(png))
}
