// ============================================================
// RUSTGAME — Building placement: heights and structure types
// The ghost, the real placement and the save loader all ask here,
// so they can never disagree.
// Pure module: no DOM, no THREE. Testable in Node.
// ============================================================

export const CELL = 3;

/** Height of a piece's centre above the floor it stands on. */
export const PIECE_LIFT = {
    foundation: 0.1,
    wall: 1.5,
    doorway: 1.5,
    ceiling: 3,
    tool_cupboard: 0.9,
    wooden_door: 1.05,
};

/** The interaction type of a structure — the same when placed and when loaded. */
export function structureType(buildType) {
    if (buildType === 'tool_cupboard') return 'tool_cupboard';
    if (buildType === 'wooden_door') return 'door';
    return 'structure';
}

/** The floor level a piece offers. A ceiling is itself the floor of the next storey. */
export function floorOf(piece) {
    if (piece.buildType === 'ceiling') return piece.y;
    return piece.y - (PIECE_LIFT[piece.buildType] ?? 0);
}

/** The highest ground under a cell, so no corner of a foundation is buried. */
export function cellGround(x, z, heightAt) {
    const half = CELL / 2;
    let high = -Infinity;
    for (const dx of [-half, 0, half]) {
        for (const dz of [-half, 0, half]) high = Math.max(high, heightAt(x + dx, z + dz));
    }
    return high;
}

/**
 * The height (centre) of a new piece in the cell at x/z.
 * @param {string} type
 * @param {number} x
 * @param {number} z
 * @param {(x:number, z:number)=>number} heightAt terrain height
 * @param {Array<{buildType:string,x:number,y:number,z:number}>} pieces what stands already
 * @param {{buildType:string,x:number,y:number,z:number}|null} target the piece under the crosshair
 */
export function placementY(type, x, z, heightAt, pieces, target = null) {
    const lift = PIECE_LIFT[type] ?? 0;
    const foundations = pieces.filter((p) => p.buildType === 'foundation');
    if (type !== 'foundation') {
        if (target) return floorOf(target) + lift;
        const under = foundations.find((p) => Math.hypot(p.x - x, p.z - z) < 0.5);
        if (under) return floorOf(under) + lift;
        return cellGround(x, z, heightAt) + lift;
    }
    // A house stays level: join a neighbour unless the ground here is higher.
    const ground = cellGround(x, z, heightAt);
    const levels = foundations
        .filter((p) => Math.abs(Math.hypot(p.x - x, p.z - z) - CELL) < 0.5)
        .map(floorOf)
        .filter((level) => level >= ground);
    return (levels.length ? Math.min(...levels) : ground) + lift;
}
