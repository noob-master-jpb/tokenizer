using JSON3


function build_vocab(pairs_path::String, output_path::String)
    tokens = String[]
    seen   = Set{String}()

    # Add token only once, preserving insertion order
    function add!(token::String)
        if token ∉ seen
            push!(seen, token)
            push!(tokens, token)
        end
    end

    # ── 1. Special tokens (no space variant) ──────────────────────────────────
    add!("<space>")
    add!("<pad>")
    add!("<unk>")
    add!("<sos>")
    add!("<eos>")

    # ── 2. Digits 0–9  (plain, then space-prefixed) ───────────────────────────
    for c in '0':'9'
        add!(string(c))
        add!(" " * string(c))
    end

    # ── 3. Common symbols (plain, then space-prefixed) ────────────────────────
    symbols = [
        '!', '"', '#', '$', '%', '&', '\'', '(', ')', '*',
        '+', ',', '-', '.', '/', ':', ';', '<', '=', '>',
        '?', '@', '[', '\\', ']', '^', '_', '`', '{', '|', '}', '~'
    ]
    for c in symbols
        add!(string(c))
        add!(" " * string(c))
    end

    # ── 4. Lowercase letters a–z (plain, then space-prefixed) ─────────────────
    for c in 'a':'z'
        add!(string(c))
        add!(" " * string(c))
    end

    # ── 5. Merged pairs from pairs_filtered.json ──────────────────────────────
    println("Loading pairs from ", pairs_path)
    data = JSON3.read(read(pairs_path, String))
    for (key, _) in data
        merged = replace(string(key), "|" => "")   # "th|e" → "the"
        add!(merged)
    end

    println("Vocab size: ", length(tokens))

    # Assign sequential 0-based indices
    vocab = Dict{String, Int}(tok => i - 1 for (i, tok) in enumerate(tokens))

    # Write sorted by index (i.e., insertion order)
    sorted = sort(collect(vocab), by = x -> x[2])

    open(output_path, "w") do io
        println(io, "{")
        for (i, (k, v)) in enumerate(sorted)
            comma   = i < length(sorted) ? "," : ""
            escaped = replace(replace(k, "\\" => "\\\\"), "\"" => "\\\"")
            println(io, "    \"", escaped, "\": ", v, comma)
        end
        println(io, "}")
    end
    println("Wrote vocab to ", output_path)
end


build_vocab("pairs_filtered.json", "vocab_map.json")
