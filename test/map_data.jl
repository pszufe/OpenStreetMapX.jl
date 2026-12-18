# Tests in this file were generated with Codex.

import HTTP

@testset "Synthetic OSM map" begin
    mktempdir() do dir
        path = joinpath(dir, "roads.osm")
        write(path, """
            <osm version="0.6">
              <bounds minlat="34.00" maxlat="34.04" minlon="-118.12" maxlon="-118.02"/>
              <node id="10" lat="34.01" lon="-118.11"/>
              <node id="20" lat="34.02" lon="-118.09"/>
              <node id="30" lat="34.03" lon="-118.07"/>
              <node id="40" lat="34.01" lon="-118.05"/>
              <node id="50" lat="34.02" lon="-118.03"/>
              <way id="100">
                <nd ref="30"/><nd ref="10"/><nd ref="20"/>
                <tag k="highway" v="residential"/>
                <tag k="name" v="Oak &amp; Main"/>
                <tag k="oneway" v="-1"/>
              </way>
              <way id="200">
                <nd ref="30"/><nd ref="40"/>
                <tag k="highway" v="primary"/>
              </way>
              <way id="300">
                <nd ref="40"/><nd ref="50"/>
                <tag k="name" v="Non-road way"/>
              </way>
            </osm>
            """)

        map = get_map_data(path; use_cache=false, only_intersections=false)

        @testset "IDs, tags and road direction" begin
            @test Set(keys(map.nodes)) == Set([10, 20, 30, 40])
            roads = Dict(way.id => way for way in map.roadways)
            @test Set(keys(roads)) == Set([100, 200])
            @test roads[100].nodes == [30, 10, 20]
            @test roads[100].tags == Dict("highway" => "residential", "name" => "Oak & Main",
                                         "oneway" => "-1")
            @test !haskey(roads[200].tags, "oneway")
            @test Set(map.e) == Set([(20, 10), (10, 30), (30, 40), (40, 30)])
            @test first(shortest_route(map, 20, 40)) == [20, 10, 30, 40]

            primary = get_map_data(dir, "roads.osm"; use_cache=false, only_intersections=false,
                                   road_levels=Set([ROAD_CLASSES["primary"]]))
            @test [way.id for way in primary.roadways] == [200]
            @test Set(keys(primary.nodes)) == Set([30, 40])
            @test Set(primary.e) == Set([(30, 40), (40, 30)])
        end

        @testset "Latitude–longitude queries" begin
            rng = StableRNGs.StableRNG(1234)
            same_seed = StableRNGs.StableRNG(1234)
            for _ in 1:8
                lat, lon = generate_point_in_bounds(rng, map)
                @test 34.00 <= lat <= 34.04
                @test -118.12 <= lon <= -118.02
                @test (lat, lon) == generate_point_in_bounds(same_seed, map)
            end
            @test point_to_nodes((34.0201, -118.0899), map) == 20
            @test point_to_nodes(LLA(34.0201, -118.0899), map) == 20
        end

        @testset "Cache reload" begin
            copied_path = joinpath(dir, "cached.osm")
            cp(path, copied_path)
            # Use the same options on both calls and require a cache hit on reload.
            first_load = get_map_data(copied_path; use_cache=true, only_intersections=false)
            @test isfile(copied_path * ".cache")
            reloaded = @test_logs (:info, r"Read map data from cache") get_map_data(
                copied_path; use_cache=true, only_intersections=false)
            @test reloaded.nodes == first_load.nodes
            @test Set(reloaded.e) == Set(first_load.e)
            @test shortest_route(reloaded, 20, 40) == shortest_route(first_load, 20, 40)
        end

        @testset "Out-of-range bounds" begin
            @test_throws ArgumentError Bounds(34.00, 91.00, -118.12, -118.02)
            invalid_path = joinpath(dir, "invalid-bounds.osm")
            write(invalid_path, """
                <osm version="0.6">
                  <bounds minlat="34.00" maxlat="91.00" minlon="-118.12" maxlon="-118.02"/>
                </osm>
                """)
            # The XML reader wraps callback exceptions. Check the rejection reason.
            diagnostic = try
                get_map_data(invalid_path; use_cache=false)
                ""
            catch err
                sprint(showerror, err)
            end
            @test occursin("Bounds out of range of LLA coordinate system", diagnostic)
        end

        @testset "Google routing with a local HTTP stub" begin
            # The polyline encodes the fixture coordinates for nodes 20, 10, 30 and 40.
            polyline = "_psnEnmwoUn}@~{B_|B_yF~{B_|B"
            success = """{"status":"OK","routes":[{"legs":[{"steps":[{"polyline":{"points":"$polyline"}}]}]}]}"""
            empty_result = """{"status":"ZERO_RESULTS","routes":[]}"""

            for (stops, body, expected) in (((20, 40), success, [20, 10, 30, 40]),
                                            ((20, 40, 30), success, [20, 10, 30, 40]),
                                            ((20, 40), empty_result, Int[]))
                received = Ref(("", ""))
                server = HTTP.serve!("127.0.0.1", 0; listenany=true) do request
                    received[] = (request.method, request.target)
                    HTTP.Response(200, ["Content-Type" => "application/json"], body)
                end

                parameters = Dict(:url => "http://127.0.0.1:$(HTTP.port(server))/directions?",
                                  :mode => "driving", :avoid => "ferries", :units => "metric")
                try
                    @test get_google_route(stops..., map, "test-key";
                                           googleapi_parameters=parameters) == (expected, "google")
                finally
                    close(server)
                end
                method, target = received[]
                @test method == "GET"
                @test startswith(target, "/directions?origin=")
                @test endswith(target, "&key=test-key")
                @test occursin("&waypoints=", target) == (length(stops) == 3)
            end
        end
    end
end
