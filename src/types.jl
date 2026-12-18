#########################
### Coordinates Types ###
#########################

"""
    LLA

Point in Latitude-Longitude-Altitude (LLA) coordinates
Used to store node data in OpenStreetMapX XML files

**Constructors**

    LLA(lat::Float64, lon::Float64)
	LLA(lat::Float64, lon::Float64, alt::Float64)
	LLA(xyz::XYZ)

**Arguments**

* `lat` : lattitude
* `lon` : Longitude
* `alt` : altitude

"""
struct LLA
    lat::Float64
    lon::Float64
    alt::Float64
end
LLA(lat, lon) = LLA(lat, lon, 0.0)

Base.isapprox(a::LLA, b::LLA) = (a.lat ≈ b.lat &&  a.lon ≈ b.lon &&  a.alt ≈ b.alt)

"""
    ECEF

Point in Earth-Centered-Earth-Fixed (ECEF) coordinates.
Global cartesian coordinate system rotating with the Earth.

**Constructors**

	ECEF(x::Float64, y::Float64, z::Float64)

"""
struct ECEF
    x::Float64
    y::Float64
    z::Float64
end

Base.isapprox(a::ECEF, b::ECEF) = (a.x ≈ b.x &&  a.y ≈ b.y &&  a.z ≈ b.z)

"""
    ENU

Point in East-North-Up (ENU) coordinates.

Local cartesian coordinate system.
Linearized about a reference point.

**Constructors**

	ENU(east::Float64, north::Float64, up::Float64)
	ENU(east::Float64, north::Float64)
	ENU(xyz::XYZ)

"""
struct ENU
    east::Float64
    north::Float64
    up::Float64
end
ENU(east, north) = ENU(east, north, 0.0)


Base.isapprox(a::ENU, b::ENU) = (a.east ≈ b.east &&  a.north ≈ b.north &&  a.up ≈ b.up)


### XYZ
#
"""
    XYZ

Helper for creating other point types in generic code
e.g. myfunc{T <: Union(ENU, LLA)}(...) = (x, y = ...; T(XY(x, y)))

**Constructors**

	XYZ(x::Float64, y::Float64, z::Float64)
	XY(x::Float64, y::Float64)
"""
struct XYZ
    x::Float64
    y::Float64
    z::Float64
end

Base.isapprox(a::XYZ, b::XYZ) = (a.x ≈ b.x &&  a.y ≈ b.y &&  a.z ≈ b.z)

XY(x, y) = XYZ(x, y, 0.0)
LLA(xyz::XYZ) = LLA(xyz.y, xyz.x, xyz.z)
ENU(xyz::XYZ) = ENU(xyz.x, xyz.y, xyz.z)

"""
	struct Ellipsoid
		a::Float64        # Semi-major axis
		b::Float64        # Semi-minor axis
		e²::Float64       # Eccentricity squared
		e′²::Float64      # Second eccentricity squared
	end
Specify datum for translation between LLA and other coordinate systems
"""
struct Ellipsoid
    a::Float64        # Semi-major axis
    b::Float64        # Semi-minor axis
    e²::Float64       # Eccentricity squared
    e′²::Float64      # Second eccentricity squared
end

"""
    ellipsoid(a::BigFloat, b::BigFloat)

Compute `a` and `b` to create an ellipsoid with a mathematical formula.

**Arguments**

* `a::BigFloat` : vertical axis of ellipsoid;
* `b::BigFloat` : horizontal axis of ellipsoid;

"""
function ellipsoid(a::BigFloat, b::BigFloat)
    e² = (a^2 - b^2) / a^2
    e′² = (a^2 - b^2) / b^2
    OpenStreetMapX.Ellipsoid(a, b, e², e′²)
end

"""
    Ellipsoid(; a::Float64 = NaN, b::Float64= NaN, f_inv::Float64= NaN)

Constructor to create an ellipsoid high `a` and wide `b` using an inverse function `f_inv`.

**Arguments**

* `a::Float64` : vertical axis of ellipsoid;
* `b::Float64` : horizontal axis of ellipsoid;
* `f_inv::Float64` : inverse function to compute the ellipsoid;

"""
function Ellipsoid(; a::Float64 = NaN, b::Float64= NaN, f_inv::Float64= NaN)
    if isnan(a) || isnan(b) == isnan(f_inv)
        throw(ArgumentError("Specify parameter 'a' and either 'b' or 'f_inv'"))
    elseif isnan(b)
        b = BigFloat(a) * (1 - inv(BigFloat(f_inv)))
        OpenStreetMapX.ellipsoid(BigFloat(a), BigFloat(b))
    else
        OpenStreetMapX.ellipsoid(BigFloat(a), BigFloat(b))
    end
end

"""
    Bounds{T <: Union{LLA, ENU}}

Bounds for the `LLA` or `ENU `coordinates.
If `T` is not given Bounds{ENU} will be created.
"""
struct Bounds{T <: Union{LLA, ENU}}
    min_y::Float64
    max_y::Float64
    min_x::Float64
    max_x::Float64
end

"""
    Bounds(min_lat, max_lat, min_lon, max_lon)

Throw an error if the lattitude (`min_lat` and `max_lat`) and longitude (`min_lon` and `max_lon`) bounds are out of range.

**Arguments**

* `min_lat::Float64` : minimum lattitude of bounds;
* `max_lat::Float64` : maximum lattitude of bounds;
* `min_lon::Float64` : minimum longitude of bounds;
* `min_lon::Float64` : maximum longitude of bounds;

"""
function Bounds(min_lat, max_lat, min_lon, max_lon)
    if !(-90 <= min_lat <= max_lat <= 90 &&
         -180 <= min_lon <= 180 &&
         -180 <= max_lon <= 180)
        throw(ArgumentError("Bounds out of range of LLA coordinate system. " *
                            "Perhaps you're looking for Bounds{ENU}(...)"))
    end
    OpenStreetMapX.Bounds{OpenStreetMapX.LLA}(min_lat, max_lat, min_lon, max_lon)
end


##################
### Main Types ###
##################

"""
An abstract type representing an element on Open Street Map
"""
abstract type
    OSMElement
end

"""
Ways in OSM data
"""
mutable struct Way <: OSMElement
    id::Int
    nodes::Vector{Int}
    tags::Dict{String,String}
    Way(id::Int) = new(id, Vector{Int}(), Dict{String,String}())
end
tags(w::Way) = w.tags

"""
Relations in OSM data
"""
mutable struct Relation <: OSMElement
    id::Int
    members::Vector{Dict{String,String}}
    tags::Dict{String,String}
    Relation(id::Int) = new(id, Vector{Dict{String,String}}(), Dict{String,String}())
end
tags(r::Relation) = r.tags

"""
Route segments between start (`node0`) and target (`node1`) node having
a defined `distance` and belonging to a `parent` highway
"""
mutable struct Segment
    node0::Int          # Source node ID
    node1::Int          # Target node ID
    nodes::Vector{Int}  # List of nodes falling within node0 and node1
    distance::Float64      # Length of the segment
    parent::Int         # ID of parent highway
end




######################
### OSM Data Types ###
######################

"""
	mutable struct OSMData
		nodes::Dict{Int,OpenStreetMapX.LLA}
		ways::Vector{OpenStreetMapX.Way}
		relations::Vector{OpenStreetMapX.Relation}
		features::Dict{Int,Tuple{String,String}}
		bounds::OpenStreetMapX.Bounds
		way_tags::Set{String}
		relation_tags::Set{String}
	end
Representation of OSM data
"""
mutable struct OSMData
	nodes::Dict{Int,OpenStreetMapX.LLA}
	ways::Vector{OpenStreetMapX.Way}
	relations::Vector{OpenStreetMapX.Relation}
	features::Dict{Int,Tuple{String,String}}
	bounds::OpenStreetMapX.Bounds
	way_tags::Set{String}
	relation_tags::Set{String}
end


OSMData() = OSMData(Dict{Int, OpenStreetMapX.LLA}(), Vector{OpenStreetMapX.Way}(),
	            Vector{OpenStreetMapX.Relation}(), Dict{Int,String}(),
	            Bounds(0.0, 0.0, 0.0, 0.0), Set{String}(), Set{String}())

function tag(osm::OSMData, node_id::Int64, key::String, value::String)
    if haskey(FEATURE_CLASSES, key)
        osm.features[node_id] = key, value
    end
    return
end

function tag(osm::OSMData, way::Way, key::String, value::String)
    push!(osm.way_tags, key)
    data_tags = tags(way)
    data_tags[key] = value
    return
end

function tag(osm::OSMData, relation::Relation, key::String, value::String)
    push!(osm.relation_tags, key)
    data_tags = tags(relation)
    data_tags[key] = value
    return
end

mutable struct DataHandle
    element::Symbol
    osm::OpenStreetMapX.OSMData
    node::Tuple{Int64,OpenStreetMapX.LLA} # initially undefined
    way::OpenStreetMapX.Way # initially undefined
    relation::OpenStreetMapX.Relation # initially undefined
    bounds::OpenStreetMapX.Bounds # initially undefined
    DataHandle() = new(:None, OpenStreetMapX.OSMData())
end

"""
    MapData(bounds, nodes, roadways, intersections, g, v, n, e, w, class)

The `MapData` represents all data that have been processed from OpenStreetMap osm file
This is the main data structure used fot map data analytics.

**Fields**

* `bounds` :  bounds of the area map (stored as a [`Bounds`](@ref) object)
* `nodes` :  dictionary of nodes representing all the objects on the map (with coordinates in East, North, Up system)
* `roadways` :  unique roads stored as a set of [`Way`](@ref)s
* `intersections` : roads intersections
* `g` : graph representing a road network, with concrete type `G <: Graphs.AbstractGraph{Int64}`
* `v` : vertices in the road network (node id .=> graph vertex)
* `n` : vector of OpenStreetMap node ids for each corresponding graph vertex
* `e` : vector of edges in the graph represented as a tuple (source,destination)
* `w` : sparse matrix of edge weights, indexed by graph id
* `class` : road class of each edge

For an undirected graph, store each traversable direction in `e` and `w`, with
a corresponding road class in `class` for each entry in `e`.
The constructor infers `G` from `g`. Construct a new `MapData` to change the graph type.
"""
mutable struct MapData{G<:Graphs.AbstractGraph{Int64}}
    bounds::Bounds{LLA}
    nodes::Dict{Int,ENU}
    roadways::Array{Way,1}
    intersections::Dict{Int,Set{Int}}
    # Transporation network graph data and helpers to increase routing speed
    g::G
    v::Dict{Int,Int}                             # (node id) => (graph vertex)
	n::Vector{Int}                             # (graph vertex) => (node id)
    e::Vector{Tuple{Int,Int}}                # Edges in graph, stored as a tuple (source,destination)
    w::SparseArrays.SparseMatrixCSC{Float64, Int}   # Edge weights, indexed by graph id
    class::Vector{Int}                           # Road class of each edge
end

function MapData(bounds, nodes, roadways, intersections, g::G, v, n, e, w,
                 class) where {G<:Graphs.AbstractGraph{Int64}}
    return MapData{G}(bounds, nodes, roadways, intersections, g, v, n, e, w, class)
end
