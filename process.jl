using Base.Threads
using JSON3


function filter_by_count(input_path::String, output_path::String, min_count::Int = 400)
    println("Loading vocab from ", input_path)
    data  = JSON3.read(read(input_path, String))
    pairs = collect(data)
    println("Loaded ", length(pairs), " entries.")

    n_slots = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    local_results = [Dict{String, Int}() for _ in 1:n_slots]

    @threads for i in eachindex(pairs)
        val = Int(pairs[i][2])
        if val >= min_count
            local_results[Threads.threadid()][string(pairs[i][1])] = val
        end
    end

    filtered = Dict{String, Int}()
    for d in local_results
        merge!(filtered, d)
    end

    removed = length(pairs) - length(filtered)
    println("Removed ", removed, " low-frequency entries (count < ", min_count, ").")
    println("Keeping ", length(filtered), " entries.")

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


filter_by_count("vocab_filtered.json", "vocab_final.json")
