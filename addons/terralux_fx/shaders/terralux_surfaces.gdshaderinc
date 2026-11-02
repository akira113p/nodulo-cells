// TERRALUX surface table, shader side. TerraluxSurfaces.apply_rows_to() uploads the whole
// table once per material; a hit or a mark then carries only the row index, so telling
// soil from stone is an array read and never a branch, a second node or a recompile.
//
// The row layout must stay in step with TerraluxSurfaces.pack_rows().

#ifndef TERRALUX_SURFACES_INC
#define TERRALUX_SURFACES_INC

// 9 shipped ids plus 7 slots for ids a buyer adds. Equal to TerraluxSurfaces.MAX_ROWS.
const int TX_SURFACES = 16;

uniform vec4 tx_surf_a[TX_SURFACES];
uniform vec4 tx_surf_b[TX_SURFACES];
uniform vec4 tx_surf_c[TX_SURFACES];
uniform vec4 tx_surf_d[TX_SURFACES];
uniform vec4 tx_surf_e[TX_SURFACES];
uniform vec4 tx_surf_f[TX_SURFACES];

int tx_surf_row(int id) {
	return clamp(id, 0, TX_SURFACES - 1);
}

// a: the colour of the ground itself (crack walls and clods are tinted with it) + chips
vec3 tx_surf_ground(int id) { return tx_surf_a[tx_surf_row(id)].rgb; }
float tx_surf_chips(int id) { return tx_surf_a[tx_surf_row(id)].a; }

// b: the colour of the dust + how much of it
vec3 tx_surf_dust(int id) { return tx_surf_b[tx_surf_row(id)].rgb; }
float tx_surf_dust_amount(int id) { return tx_surf_b[tx_surf_row(id)].a; }

// c: how the dust behaves. rise 0 hangs at ankle height, 1 climbs like a soil column;
// drift is how far the ring crawls outward in metres; life is its seconds; grain is the
// size of one solid piece.
float tx_surf_dust_rise(int id) { return tx_surf_c[tx_surf_row(id)].x; }
float tx_surf_dust_drift(int id) { return tx_surf_c[tx_surf_row(id)].y; }
float tx_surf_dust_life(int id) { return tx_surf_c[tx_surf_row(id)].z; }
float tx_surf_grain(int id) { return tx_surf_c[tx_surf_row(id)].w; }

// d: the crack. amount 0 means this ground does not crack at all (sand, snow, ash);
// style 0 forked, 1 straight and jointed (stone, wood), 2 a soft rim only (mud, snow);
// depth is how much darker the groove is; life is how long it stays before it fades.
float tx_surf_crack(int id) { return tx_surf_d[tx_surf_row(id)].x; }
float tx_surf_crack_style(int id) { return tx_surf_d[tx_surf_row(id)].y; }
float tx_surf_crack_depth(int id) { return tx_surf_d[tx_surf_row(id)].z; }
float tx_surf_crack_life(int id) { return tx_surf_d[tx_surf_row(id)].w; }

// e: what is left behind. shard_style 0 wedge, 1 flat plate, 2 rounded clod, 3 none;
// mark_depth is how dark a footprint is and mark_life how long it lasts.
float tx_surf_shard(int id) { return tx_surf_e[tx_surf_row(id)].x; }
float tx_surf_shard_style(int id) { return tx_surf_e[tx_surf_row(id)].y; }
float tx_surf_mark_depth(int id) { return tx_surf_e[tx_surf_row(id)].z; }
float tx_surf_mark_life(int id) { return tx_surf_e[tx_surf_row(id)].w; }

// f: bounce is how lively the grit is on this ground (gravel skips, mud does not),
// gravity scales how fast a piece falls, and duration is the length of a one-shot on
// this ground in seconds.
float tx_surf_bounce(int id) { return tx_surf_f[tx_surf_row(id)].x; }
float tx_surf_gravity(int id) { return tx_surf_f[tx_surf_row(id)].y; }
float tx_surf_duration(int id) { return tx_surf_f[tx_surf_row(id)].z; }

#endif
