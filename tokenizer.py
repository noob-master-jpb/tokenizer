import json

# pairs_filtered.json keys are "th|e" — convert to ("th", "e") tuple keys
with open('pairs_filtered.json', 'r') as f:
    raw_pairs = json.load(f)

data = {tuple(k.split('|')): v for k, v in raw_pairs.items()}

# vocab_map.json: token → index
with open('vocab_map.json', 'r') as f:
    vocab = json.load(f)

word = "crystalized mountain peaks jyotipriya"


def tokenize(word, initial=None):
    subs = initial if initial is not None else list(word)
    while len(subs) > 1:
        best_cohesion = 0
        best_id       = -1

        for i in range(len(subs) - 1):
            combined = subs[i] + subs[i+1]
            if combined not in vocab:       # only merge into known tokens
                continue

            pair = (subs[i], subs[i+1])
            f_ab = data.get(pair, 0)
            if f_ab == 0:
                continue

            if f_ab > best_cohesion:
                best_cohesion = f_ab
                best_id       = i

        if best_id == -1:
            break

        subs[best_id] = subs[best_id] + subs[best_id + 1]
        subs.pop(best_id + 1)

    return subs


def process_sentence(sentence):
    words  = sentence.split()
    tokens = ["<sos>"] + tokenize(words[0])

    for i in range(1, len(words)):
        # Pass " " + first_char as the initial first sub so space is
        # considered during merging (e.g. " m" can merge with "o" → " mo")
        initial = [" " + words[i][0]] + list(words[i][1:])
        tokens.extend(tokenize(None, initial=initial))

    tokens.append("<eos>")
    return tokens


if __name__ == "__main__":
    tokens = process_sentence(word)
    print("Tokens:", tokens)
    ids = [vocab.get(t, vocab["<unk>"]) for t in tokens]
    print("IDs:   ", ids)
