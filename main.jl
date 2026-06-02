using Base.Threads
using JSON3


# ---------------------------------------------------------------------------
# Line processing
# ---------------------------------------------------------------------------

function process_line(line::String)
    line = lowercase(line)
    line = replace(line, r"[^\p{L}]+" => " ")
    line = split(line)
    for i in 2:length(line)
        line[i] = " " * line[i]
    end
    return line
end


# ---------------------------------------------------------------------------
# Vocab I/O
# ---------------------------------------------------------------------------

function save_vocab(vocab::Dict{String, Int}, output_path::String)
    open(output_path, "w") do io
        JSON3.pretty(io, vocab)
    end
    println("wrote json to ", output_path)
end

function save_vocab_sorted(vocab::Dict{String, Int}, output_path::String)
    sorted = sort(collect(vocab), by = x -> x[2], rev = true)
    open(output_path, "w") do io
        println(io, "{")
        for (i, (k, v)) in enumerate(sorted)
            comma = i < length(sorted) ? "," : ""
            println(io, "    \"", k, "\": ", v, comma)
        end
        println(io, "}")
    end
    println("wrote sorted json to ", output_path)
end

function load_vocab(path::String)
    if !isfile(path)
        return Dict{String, Int}()
    end
    data = JSON3.read(read(path, String))
    vocab = Dict{String, Int}()
    for (word, count) in data
        vocab[string(word)] = Int(count)
    end
    return vocab
end


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function merge_counts!(base::Dict{String, Int}, extra::Dict{String, Int})
    for (word, count) in extra
        base[word] = get(base, word, 0) + count
    end
end

function resolve_workers(workers::Union{Int, Nothing})
    if workers === nothing
        return Threads.nthreads()
    end
    if workers < 1
        error("workers must be >= 1 or nothing")
    end
    return workers
end


# ---------------------------------------------------------------------------
# Counting
# ---------------------------------------------------------------------------

function build_vocab_counts(file_path::String, workers::Union{Int, Nothing} = nothing)
    n_threads = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    maps = [Dict{String, Int}() for _ in 1:n_threads]
    println("Using ", Threads.nthreads(:default), " thread(s) for counting.")

    file = readlines(file_path)
    println("Total lines: ", length(file))

    @threads for i in eachindex(file)
        local_map = maps[Threads.threadid()]
        for word in process_line(file[i])
            local_map[word] = get(local_map, word, 0) + 1
        end
    end

    merged = Dict{String, Int}()
    for local_map in maps
        merge_counts!(merged, local_map)
    end
    println("merged has ", length(merged), " unique words.")
    return merged
end

function vocab_count(file_path::String, output::String, workers::Union{Int, Nothing} = nothing)
    merged = build_vocab_counts(file_path, workers)
    save_vocab(merged, output)
end

function vocab_update(new_file::String, existing_vocab_path::String, output::String = existing_vocab_path, workers::Union{Int, Nothing} = nothing)
    existing = load_vocab(existing_vocab_path)
    delta = build_vocab_counts(new_file, workers)
    merge_counts!(existing, delta)
    println("updated vocab has ", length(existing), " unique words.")
    save_vocab(existing, output)
end


# ---------------------------------------------------------------------------
# Filtering  (from filter.jl)
# ---------------------------------------------------------------------------

# Returns true only if every character is an ASCII letter or a leading space.
# (Tokens after the first get a prepended space in process_line, so we allow it.)
function is_english(word::String)::Bool
    for c in word
        if !(isascii(c) && (isletter(c) || c == ' '))
            return false
        end
    end
    return true
end

function filter_vocab(input_path::String, output_path::String, max_len::Int = 9)
    println("Loading vocab from ", input_path)
    data  = JSON3.read(read(input_path, String))
    pairs = collect(data)
    println("Loaded ", length(pairs), " entries.")

    n_slots = Threads.nthreads(:default) + Threads.nthreads(:interactive)
    local_results = [Dict{String, Int}() for _ in 1:n_slots]

    @threads for i in eachindex(pairs)
        key = string(pairs[i][1])
        val = Int(pairs[i][2])
        if is_english(key) && length(key) <= max_len
            local_results[Threads.threadid()][key] = val
        end
    end

    filtered = Dict{String, Int}()
    for d in local_results
        merge!(filtered, d)
    end

    removed = length(pairs) - length(filtered)
    println("Removed ", removed, " non-English / too-long entries.")
    println("Keeping ", length(filtered), " entries.")

    open(output_path, "w") do io
        JSON3.pretty(io, filtered)
    end
    println("Wrote filtered vocab to ", output_path)
end


# ---------------------------------------------------------------------------
# Count threshold filtering  (from process.jl)
# ---------------------------------------------------------------------------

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

    save_vocab_sorted(filtered, output_path)
end