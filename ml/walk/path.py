"""Is something in the way? Works on a depth map: for each point of the picture, how many metres it is away.

  1. Ground. On a flat ground, 1/distance changes evenly over the picture (1/z = a*x + b*y + c). So we look for the
     a, b, c that fit the most points in the lower part of the picture (RANSAC), and get the height and lean of the phone.
  2. Path. For every point we know how high it is above that ground, how far to the side and how far ahead.
  3. Obstacle. The nearest surface, at least as large as a hand, that is as wide as the body and between shin and head.

The same steps are in app/lib/walk/path.dart.
"""

from dataclasses import dataclass

import numpy as np

HALF_WIDTH = 0.4  # metres to each side of the middle: the width of a person with a little room
LOWEST, HIGHEST = 0.25, 2.0  # metres above the ground. Lower things are lost in the noise of the depth map
LOWEST_WITHOUT_GROUND = 0.9  # when the ground is not seen, only things at the height of the chest count
FARTHEST = 6.0
SMALLEST = 0.02  # square metres, about the size of a hand
SLICE = 0.3  # an obstacle may be this deep, in metres
PHONE_HEIGHT = 1.3  # metres: a phone held or worn at the chest
SCALES = (0.6, 1.5)  # the model may be wrong by this much. A "ground" that needs more correction is a table or a roof
TRIES = 200
UPRIGHT = 1.5  # a wall is about as far away at the top as at the bottom. A road is much farther away at the top
LEAST_GROUND = 0.15  # share of the lower half that must lie on the ground


@dataclass
class Ground:
    a: float
    b: float
    c: float

    @property
    def height(self):
        """How high the phone is above the ground, in the metres of the depth map."""
        return 1 / float(np.sqrt(self.a**2 + self.b**2 + self.c**2))

    @property
    def scale(self):
        """The model is often wrong by the same factor everywhere. The known height of the phone shows this factor."""
        return PHONE_HEIGHT / self.height


@dataclass
class Found:
    ahead: float | None  # metres to the nearest obstacle, or None when the path looks free
    side: float  # where it is: metres to the right (+) or left (-) of the middle
    place: tuple | None  # its middle in the picture, from 0 to 1
    ground: Ground | None


def rays(shape, focal):
    """The direction of each point of the picture: x to the right, y down, and always 1 forward."""
    high, wide = shape
    x = (np.arange(wide) + 0.5 - wide / 2) / focal
    y = (np.arange(high) + 0.5 - high / 2) / focal
    return np.meshgrid(x, y)


def find_ground(depth, x, y):
    high, step = depth.shape[0], max(1, depth.shape[0] // 60)  # a few thousand points of the lower half are enough
    z = depth[high // 2 :: step, ::step].ravel()
    total = len(z)
    use = (z > 0) & (z < 15)
    z = z[use]
    points = np.stack([x[high // 2 :: step, ::step].ravel()[use], y[high // 2 :: step, ::step].ravel()[use], np.ones(len(z))], 1)
    if len(z) < 50:
        return None
    best, most, number = None, 0, 1
    for _ in range(TRIES):
        three = []
        for _ in range(3):  # simple made-up numbers, always the same ones, so the same picture gives the same answer
            number = (number * 1103515245 + 12345) % 2**31
            three.append((number >> 8) % len(z))
        g = solve(points[three], 1 / z[three])
        if g is None or not _possible(g):
            continue
        on = _on_ground(g, points, z)
        if on.sum() > most:
            best, most = on, on.sum()
    if best is None or most < LEAST_GROUND * total:
        return None
    # The best plane through all points on the ground: z * (a*x + b*y + c) should be 1 everywhere.
    rows = points[best] * z[best][:, None]
    g = solve(rows.T @ rows, rows.sum(0))
    return Ground(*map(float, g)) if g is not None and _possible(g) else None


def solve(m, v):
    """Three equations with three unknowns (Cramer's rule)."""
    whole = np.linalg.det(m)
    if abs(whole) < 1e-9:
        return None
    return np.array([np.linalg.det(np.where(np.arange(3) == i, np.asarray(v)[:, None], m)) for i in range(3)]) / whole


def _possible(g):
    length = np.linalg.norm(g)
    if not SCALES[0] <= PHONE_HEIGHT * length <= SCALES[1]:
        return False
    return g[1] / length > 0.64 and abs(g[0]) / length < 0.42  # leaning at most 50 degrees forward and 25 to the side


def _on_ground(g, points, z):
    return np.abs(1 - z * (points @ g)) / np.linalg.norm(g) < 0.04 + 0.02 * z


def _upright(depth):
    """Is the middle of the picture a wall, and not a road that was not recognised as the ground?"""
    high, wide = depth.shape
    middle = depth[:, wide // 3 : wide - wide // 3]
    top, bottom = (np.median(part[part > 0]) if (part > 0).any() else 0 for part in (middle[high * 3 // 10 : high // 2], middle[high * 8 // 10 :]))
    return 0 < top < UPRIGHT * bottom


def look(depth, focal, correct=True, turn=0):
    """depth in metres (0 = not known), focal = focal length of the camera in points of this depth map.
    turn = look for a path so many degrees to the right of straight ahead. Only the measuring uses it, to get more cases."""
    x, y = rays(depth.shape, focal)
    ground = find_ground(depth, x, y)
    if ground is None and not _upright(depth):
        return Found(None, 0, None, None)
    g = ground or Ground(0, 1 / 1.3, 0)  # no ground in view, for example in front of a wall: a phone held straight at 1.3 m
    down = np.array([g.a, g.b, g.c]) * g.height
    above = g.height
    if ground and correct:
        depth, above = depth * ground.scale, PHONE_HEIGHT
    forward = np.array([0, 0, 1]) - down[2] * down
    forward /= np.linalg.norm(forward)
    right = np.cross(down, forward)
    turn = np.radians(turn)
    forward, right = np.cos(turn) * forward + np.sin(turn) * right, np.cos(turn) * right - np.sin(turn) * forward
    height = above - depth * (x * down[0] + y * down[1] + down[2])
    side = depth * (x * right[0] + y * right[1] + right[2])
    ahead = depth * (x * forward[0] + y * forward[1] + forward[2])
    way = (depth > 0) & (np.abs(side) < HALF_WIDTH) & (height > (LOWEST if ground else LOWEST_WITHOUT_GROUND)) & (height < HIGHEST) & (ahead > 0.2) & (ahead < FARTHEST)
    rows, columns = np.nonzero(way)
    order = np.argsort(ahead[way])
    distance, area = ahead[way][order], (depth[way][order] / focal) ** 2  # how large one point is, in square metres
    sums = np.concatenate([[0], np.cumsum(area)])
    ends = np.searchsorted(distance, distance + SLICE)
    enough = np.nonzero(sums[ends] - sums[:-1] >= SMALLEST)[0]
    if not len(enough):
        return Found(None, 0, None, ground)
    first = enough[0]
    its = order[first:ends[first]]
    place = ((columns[its].mean() + 0.5) / depth.shape[1], (rows[its].mean() + 0.5) / depth.shape[0])
    return Found(float(distance[first]), float(side[way][its].mean()), place, ground)
