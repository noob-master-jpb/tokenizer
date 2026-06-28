using Base.Threads
using JSON3


# Returns true only if every character is an ASCII letter or a leading space.
# (Tokens after the first get a prepended space in process_line, so we allow it.)
function is_english(word::String)::Bool
    for (i, c) in enumerate(word)
        if !(isascii(c) && (isletter(c) || (i == 1 && c == ' ')))
            return false
        end
    end
    return true
end


function filter_vocab(input_path::String, output_path::String)
    println("Loading vocab from ", input_path)
    data  = JSON3.read(read(input_path, String))
    pairs = collect(data)   # Vector of (Symbol => Int) pairs
    println("Loaded ", length(pairs), " entries.")

    # One dict per possible threadid — same pattern as main.jl
    n_slots = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    local_results = [Dict{String, Int}() for _ in 1:n_slots]

    @threads for i in eachindex(pairs)
        key = string(pairs[i][1])
        val = Int(pairs[i][2])
        if is_english(key) && length(lstrip(key)) <= 9
            local_results[Threads.threadid()][key] = val
        end
    end

    # Merge thread-local dicts (serial, fast)
    filtered = Dict{String, Int}()
    for d in local_results
        merge!(filtered, d)
    end

    removed = length(pairs) - length(filtered)
    println("Removed ", removed, " non-English entries.")
    println("Keeping ", length(filtered), " entries.")

    open(output_path, "w") do io
        JSON3.pretty(io, filtered)
    end
    println("Wrote filtered vocab to ", output_path)
end


filter_vocab("words_raw.json", "words_filtered.json")
