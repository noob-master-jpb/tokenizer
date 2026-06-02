using Base.Threads
using JSON3


function filter_pairs(input_path::String, output_path::String, max_len::Int = 6)
    println("Loading pairs from ", input_path)
    data    = JSON3.read(read(input_path, String))
    entries = collect(data)
    println("Loaded ", length(entries), " pairs.")

    # Thread-local dicts — no locks needed
    n_slots = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    local_results = [Dict{String, Int}() for _ in 1:n_slots]

    @threads for i in eachindex(entries)
        key = string(entries[i][1])
        val = Int(entries[i][2])
        if length(key) <= max_len && val >= 9_000
            local_results[Threads.threadid()][key] = val
        end
    end

    filtered = Dict{String, Int}()
    for d in local_results
        for (k, v) in d
            filtered[k] = v
        end
    end

    removed = length(entries) - length(filtered)
    println("Removed ", removed, " pairs with key length > ", max_len, ".")
    println("Keeping ", length(filtered), " pairs.")

    # Sort by count descending
    sorted = sort(collect(filtered), by = x -> x[2], rev = true)

    open(output_path, "w") do io
        println(io, "{")
        for (i, (k, v)) in enumerate(sorted)
            comma = i < length(sorted) ? "," : ""
            println(io, "    \"", k, "\": ", v, comma)
        end
        println(io, "}")
    end
    println("Wrote to ", output_path)
end


filter_pairs("pairs.json", "pairs_filtered.json")
