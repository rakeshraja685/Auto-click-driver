package com.autoclicker.driver

import com.autoclicker.driver.BoundedTreeScan.Result
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BoundedTreeScanTest {

    /** Minimal tree node: an id plus child ids; a null child id means unavailable. */
    private class FakeNode(val id: String, val children: List<FakeNode?> = emptyList())

    private fun scan(root: FakeNode, depthLimit: Int = BoundedTreeScan.MAX_DEPTH,
                     nodeLimit: Int = BoundedTreeScan.MAX_NODES): Result<FakeNode> =
        BoundedTreeScan.scan(root, depthLimit, nodeLimit,
            childCount = { it.children.size },
            child = { node, index -> node.children[index] })

    @Test
    fun completeTreeCollectsEveryNodeAndParent() {
        val leafA = FakeNode("a")
        val leafB = FakeNode("b")
        val branch = FakeNode("branch", listOf(leafA, leafB))
        val root = FakeNode("root", listOf(branch, FakeNode("c")))

        val result = scan(root)

        assertTrue(result.complete)
        assertEquals(listOf("root", "branch", "a", "b", "c"), result.entries.map { it.value.id })
        assertEquals(null, result.entries.first().parent)
        assertEquals("root", result.entries.first { it.value.id == "branch" }.parent?.id)
        assertEquals("branch", result.entries.first { it.value.id == "a" }.parent?.id)
    }

    @Test
    fun depthLimitMarksScanIncompleteWithoutReadingDeeperChildren() {
        var node = FakeNode("leaf")
        repeat(30) { depth -> node = FakeNode("n$depth", listOf(node)) }
        var acquired = 0

        val result = BoundedTreeScan.scan(node, childCount = { it.children.size },
            child = { parent, index -> acquired++; parent.children[index] })

        assertFalse(result.complete)
        assertEquals(24, acquired)
        assertEquals(25, result.entries.size)
    }

    @Test
    fun nodeLimitMarksScanIncomplete() {
        val root = FakeNode("root", (1..10).map { FakeNode("child$it") })

        val result = scan(root, nodeLimit = 5)

        assertFalse(result.complete)
        assertEquals(5, result.entries.size)
    }

    @Test
    fun nodeLimitStopsAcquiringChildren() {
        var acquired = 0
        val root = FakeNode("root", (1..10).map { FakeNode("child$it") })

        val result = BoundedTreeScan.scan(root, nodeLimit = 5,
            childCount = { it.children.size },
            child = { node, index -> acquired++; node.children[index] })

        assertFalse(result.complete)
        assertEquals(5, result.entries.size)
        assertEquals(4, acquired)
    }

    @Test
    fun unavailableChildMarksScanIncomplete() {
        val root = FakeNode("root", listOf(FakeNode("a"), null, FakeNode("b")))

        val result = scan(root)

        assertFalse(result.complete)
        assertEquals(listOf("root", "a", "b"), result.entries.map { it.value.id })
    }

    @Test
    fun exactLimitWithoutMoreChildrenStaysComplete() {
        val root = FakeNode("root", listOf(FakeNode("a"), FakeNode("b")))

        val result = scan(root, nodeLimit = 3)

        assertTrue(result.complete)
        assertEquals(3, result.entries.size)
    }
}
