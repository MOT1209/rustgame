import { describe, expect, it } from 'vitest';
import { cellGround, placementY, structureType } from '../js/world/building-placement.js';

const hill = () => 7.5;
const slope = (x) => x * 0.5;
const piece = (buildType, x, y, z = 0) => ({ buildType, x, y, z });

describe('structureType', () => {
    it('gives a loaded door the type a placed door has', () => {
        expect(structureType('wooden_door')).toBe('door');
        expect(structureType('tool_cupboard')).toBe('tool_cupboard');
        expect(structureType('doorway')).toBe('structure');
    });
});

describe('placementY', () => {
    it('puts a foundation on the terrain, not at sea level', () => {
        expect(placementY('foundation', 60, 0, hill, [])).toBeCloseTo(7.6);
    });

    it('uses the highest ground under the cell', () => {
        expect(cellGround(6, 0, slope)).toBeCloseTo(3.75);
    });

    it('keeps neighbouring foundations level downhill', () => {
        const first = piece('foundation', 6, placementY('foundation', 6, 0, slope, []));
        expect(placementY('foundation', 3, 0, slope, [first])).toBeCloseTo(first.y);
    });

    it('does not bury a neighbour uphill', () => {
        const first = piece('foundation', 6, placementY('foundation', 6, 0, slope, []));
        expect(placementY('foundation', 9, 0, slope, [first])).toBeCloseTo(cellGround(9, 0, slope) + 0.1);
    });

    it('stands a wall on its foundation wherever the player aims', () => {
        const base = piece('foundation', 60, 7.6);
        expect(placementY('wall', 60, 0, hill, [base], base)).toBeCloseTo(9);
        expect(placementY('wall', 60, 0, hill, [base])).toBeCloseTo(9);
    });

    it('puts a ceiling on top of the wall, and the next storey on the ceiling', () => {
        const wall = piece('wall', 60, 9);
        expect(placementY('ceiling', 60, 0, hill, [wall], wall)).toBeCloseTo(10.5);
        const ceiling = piece('ceiling', 60, 10.5);
        expect(placementY('wall', 60, 0, hill, [ceiling], ceiling)).toBeCloseTo(12);
    });
});
