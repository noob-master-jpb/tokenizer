using Base.Threads
using JSON3


function count_pairs(input_path::String, output_path::String)
    println("Loading vocab from ", input_path)
    data    = JSON3.read(read(input_path, String))
    entries = collect(data)
    println("Loaded ", length(entries), " words.")

    # Thread-local accumulator dicts — no locks needed
    n_slots = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    local_results = [Dict{String, Int}() for _ in 1:n_slots]

    @threads for i in eachindex(entries)
        word      = lstrip(string(entries[i][1]))   # strip leading space
        freq      = Int(entries[i][2])
        n         = length(word)                    # safe: all words are ASCII
        local_map = local_results[Threads.threadid()]

        # For each window, enumerate every split point so (th,e) and (t,he) are distinct
        for len in 2:n
            for start in 1:(n - len + 1)
                for split in 1:(len - 1)
                    left  = word[start           : start + split - 1]
                    right = word[start + split   : start + len   - 1]
                    key   = left * "|" * right
                    local_map[key] = get(local_map, key, 0) + freq
                end
            end
        end
    end

    # Merge thread-local dicts
    merged = Dict{String, Int}()
    for d in local_results
        for (k, v) in d
            merged[k] = get(merged, k, 0) + v
        end
    end
    println("Found ", length(merged), " unique pairs.")

    # Sort by count descending
    sorted = sort(collect(merged), by = x -> x[2], rev = true)

    open(output_path, "w") do io
        println(io, "{")
        for (i, (k, v)) in enumerate(sorted)
            comma = i < length(sorted) ? "," : ""
            println(io, "    \"", k, "\": ", v, comma)
        end
        println(io, "}")
    end
    println("Wrote pairs to ", output_path)
end


count_pairs("words.json", "pairs.json")
