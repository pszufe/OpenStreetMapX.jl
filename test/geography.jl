# Tests in this file were generated with Codex.

@testset "WGS 84 coordinate conversions" begin
    # At (0°, -90°), up points along -Y, east along +X and north along +Z.
    # The WGS 84 equatorial radius is 6_378_137 m.
    reference = LLA(0.0, -90.0, 0.0)
    reference_ecef = ECEF(0.0, -6_378_137.0, 0.0)
    elevated = LLA(0.0, -90.0, 125.0)
    elevated_ecef = ECEF(0.0, -6_378_262.0, 0.0)
    offset = ENU(3.0, 4.0, 12.0)
    offset_ecef = ECEF(3.0, -6_378_149.0, 4.0)

    # Millimetre tolerance for distances and 1e-8 degrees for angles.
    @test distance(ECEF(reference, WGS84), reference_ecef) <= 0.001
    @test distance(ECEF(elevated, WGS84), elevated_ecef) <= 0.001
    @test distance(ENU(reference, reference, WGS84), ENU(0.0, 0.0, 0.0)) <= 0.001
    @test distance(ENU(elevated_ecef, reference, WGS84), ENU(0.0, 0.0, 125.0)) <= 0.001
    @test distance(ENU(offset_ecef, reference, WGS84), offset) <= 0.001
    @test distance(ECEF(offset, reference, WGS84), offset_ecef) <= 0.001

    for recovered in (LLA(elevated_ecef, WGS84), LLA(ENU(elevated, reference), reference))
        @test isapprox(recovered.lat, 0.0; atol=1e-8, rtol=0)
        @test isapprox(recovered.lon, -90.0; atol=1e-8, rtol=0)
        @test isapprox(recovered.alt, 125.0; atol=0.001, rtol=0)
    end
end

@testset "OSGB36 ENU to LLA round trip" begin
    bounds = Bounds(50.0, 52.0, -2.0, 0.0)
    origin = LLA(51.0, -1.0, 0.0)
    point = LLA(51.001, -0.998, 50.0)

    for (name, reference) in (("Reference point", origin), ("Bounds", bounds))
        @testset "$name" begin
            offset = ENU(point, reference, OSGB36)
            recovered = LLA(offset, reference, OSGB36)
            # The angle tolerance is about one millimetre at this latitude.
            @test isapprox(recovered.lat, point.lat; atol=1e-8, rtol=0)
            @test isapprox(recovered.lon, point.lon; atol=1e-8, rtol=0)
            @test isapprox(recovered.alt, point.alt; atol=0.001, rtol=0)
        end
    end
end

@testset "ENU node queries" begin
    origin = ENU(0.0, 0.0, 0.0)
    nodes = Dict(10 => origin, 20 => ENU(3.0, 4.0, 0.0),
                 30 => ENU(-3.0, 4.0, 0.0), 40 => ENU(0.0, 0.0, 9.0))
    tied_nodes = Set([20, 30])
    @test nearest_node(nodes, origin) == 10
    @test nearest_node(nodes, nodes[40]) == 40
    @test nearest_node(nodes, origin, tied_nodes) in tied_nodes
    @test nearest_node(nodes, ENU(2.0, 4.0, 0.0), tied_nodes) == 20

    # The 3–4–5 offsets lie exactly on the excluded boundary at 5 m.
    @test Set(nodes_within_range(nodes, origin, 4.9)) == Set([10])
    @test Set(nodes_within_range(nodes, origin, 5.0)) == Set([10])
    @test Set(nodes_within_range(nodes, origin, 5.1)) == Set([10, 20, 30])
    @test isempty(nodes_within_range(nodes, origin, tied_nodes, 5.0))
    @test Set(nodes_within_range(nodes, origin, tied_nodes, 5.1)) == tied_nodes

    # Averaging the three selected points gives (0, 8/3, 3) metres.
    @test distance(centroid(nodes, [20, 30, 40]), ENU(0.0, 8 / 3, 3.0)) <= 1e-9
end
