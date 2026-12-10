package com.autoclicker.driver

/**
 * Bounded depth-first tree collection shared by the accessibility scan.
 *
 * A scan is complete only when no subtree was cut off by the depth limit, the
 * node limit, or an unavailable child. Incomplete scans must never be used to
 * decide that a single Accept control is unambiguous.
 *
 * Children are addressed by index so the scan can stop exactly at the budget:
 * no node is ever acquired and then dropped, and every acquired node is
 * returned in [Result.entries] for the caller to recycle.
 */
object BoundedTreeScan {
    const val MAX_DEPTH = 24
    const val MAX_NODES = 600

    data class Entry<T>(val value: T, val parent: T?)

    data class Result<T>(val entries: List<Entry<T>>, val complete: Boolean)

    fun <T> scan(
        root: T,
        depthLimit: Int = MAX_DEPTH,
        nodeLimit: Int = MAX_NODES,
        childCount: (T) -> Int,
        child: (T, Int) -> T?
    ): Result<T> {
        require(depthLimit >= 0) { "depthLimit must not be negative" }
        require(nodeLimit > 0) { "nodeLimit must be positive" }

        val entries = mutableListOf(Entry(root, null))
        var complete = true

        fun visit(node: T, depth: Int) {
            val count = childCount(node)
            if (count <= 0) return
            if (depth >= depthLimit) {
                complete = false
                return
            }
            for (index in 0 until count) {
                if (entries.size >= nodeLimit) {
                    complete = false
                    return
                }
                val childNode = child(node, index)
                if (childNode == null) {
                    complete = false
                    continue
                }
                entries.add(Entry(childNode, node))
                visit(childNode, depth + 1)
            }
        }

        visit(root, 0)
        return Result(entries, complete)
    }
}
