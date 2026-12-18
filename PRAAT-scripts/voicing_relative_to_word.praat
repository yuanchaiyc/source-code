# Percentage of voicing of the intervals with one label (default: "c" on tier 3).
#
# Measure: the "Fraction of locally unvoiced frames" of Praat's Voice report, reported as percent VOICED.
# It is computed here directly from the pitch frames, with the same definition, because in newer Praat
# versions the Voice report itself stops with "Too few pulses" on intervals with little or no voicing.
# The interval is cut out of the sound and analysed on its own. A pitch frame is voiced when
#   1. its strongest pitch candidate between the pitch floor and ceiling (75-300 Hz) has a strength of at
#      least the voicing threshold (0.45), and
#   2. its level is at least the silence threshold (0.06 = 6%) of
#      the loudest point of the WORD (tier 1) that contains the interval.
# Each frame is judged on its own; neighbouring frames play no role.
# The settings can be changed in the form. The defaults (75-300 Hz, silence 0.06, voicing 0.45) were chosen
# for voicing during oral stop closures in recordings with background noise at about 5% of the word's
# peak. Raise the ceiling above the speaker's highest pitch for high-pitched voices, and the silence
# threshold for noisier recordings; use the same values for everything that is compared.
# (laryngeal_script.praat and Praat's Voice report use 0.03 for silence; that script uses 50-600 Hz.) The Voice
# report's other two settings (maximum period factor 1.3, maximum amplitude factor 1.6) only affect jitter
# and shimmer, not voicing, so they are not in the form.
#
# How rule 2 is applied: Praat measures level against the peak of the sound it is given, here the cut-out
# interval. The threshold is therefore rescaled to
#      silence threshold * (peak of the word) / (peak of the interval)
# which is the same level as 6% (at 0.06) of the word's peak. If that is above 1, no frame can reach it: 0% voiced.
# The word is the interval of the word tier that contains the midpoint of the measured interval.
#
# Input: a folder with .wav files and TextGrids of the same name. Stereo files: channel 1 only.
# Output: voicing_relative_to_word.csv (UTF-8) in the output folder, one row per measured interval. An existing file of that
# name is overwritten.
# The settings used are written in the last columns.
# If a sound and its TextGrid differ in duration by more than 50 ms, its intervals get NA and a warning.
# Intervals shorter than 2 / pitch floor (27 ms at 75 Hz) get NA: Praat needs that much sound.
# The first and last 1 / pitch floor (13 ms at 75 Hz) of an interval have no pitch frames, for the same reason.

form Percentage of voicing, relative to the word's peak
    comment Folder with the .wav and .TextGrid files
    text Input_folder
    comment Folder where voicing_relative_to_word.csv is written
    text Output_folder
    natural Target_tier 3
    word Target_label c
    natural Word_tier 1
    comment Voicing settings (as in the Voice report)
    positive Pitch_floor_(Hz) 75
    positive Pitch_ceiling_(Hz) 300
    real Silence_threshold 0.06
    real Voicing_threshold 0.45
endform

# check the settings
if pitch_ceiling <= pitch_floor
    exitScript: "Pitch_ceiling must be higher than Pitch_floor."
endif
if silence_threshold = undefined or silence_threshold < 0 or silence_threshold > 1
    exitScript: "Silence_threshold must be between 0 and 1 (Praat's default is 0.03)."
endif
if voicing_threshold = undefined or voicing_threshold < 0 or voicing_threshold > 1
    exitScript: "Voicing_threshold must be between 0 and 1 (Praat's default is 0.45)."
endif
# the shortest stretch Praat's pitch analysis accepts: two periods of the pitch floor (27 ms at 75 Hz)
min_dur = 2 / pitch_floor

input_folder$ = replace_regex$ (input_folder$, "^[ \t""]+|[ \t""]+$", "", 0)
output_folder$ = replace_regex$ (output_folder$, "^[ \t""]+|[ \t""]+$", "", 0)
if input_folder$ = ""
    exitScript: "Please fill in Input_folder (the folder with the .wav and .TextGrid files)."
endif
if output_folder$ = ""
    exitScript: "Please fill in Output_folder (where voicing_relative_to_word.csv is written)."
endif
if right$ (input_folder$, 1) <> "/" and right$ (input_folder$, 1) <> "\"
    input_folder$ = input_folder$ + "/"
endif
if right$ (output_folder$, 1) <> "/" and right$ (output_folder$, 1) <> "\"
    output_folder$ = output_folder$ + "/"
endif
output_file$ = output_folder$ + "voicing_relative_to_word.csv"

list = Create Strings as file list: "files", input_folder$ + "*.wav"
nfiles = Get number of strings
if nfiles = 0
    removeObject: list
    exitScript: "No .wav files in ", input_folder$
endif

# UTF-8, so that letters such as a-tilde are written correctly; set back to Praat's default at the end
Text writing preferences: "UTF-8"
writeFileLine: output_file$, "Filename,word,label,start_ms,end_ms,dur_ms,n_frames,word_peak_over_interval_peak,silence_threshold_rescaled,pct_voiced,pct_unvoiced,note,pitch_floor,pitch_ceiling,silence_threshold,voicing_threshold"

nrows = 0
nna = 0
skipped$ = ""
mism$ = ""
for ifile to nfiles
    selectObject: list
    file$ = Get string: ifile
    base$ = left$ (file$, length (file$) - 4)
    tgfile$ = input_folder$ + base$ + ".TextGrid"
    if not fileReadable (tgfile$)
        skipped$ = skipped$ + newline$ + "  " + base$ + " (no TextGrid)"
    else
        tg = Read from file: tgfile$
        ntiers = Get number of tiers
        ok = 0
        if target_tier <= ntiers and word_tier <= ntiers
            ok1 = Is interval tier: target_tier
            ok2 = Is interval tier: word_tier
            ok = ok1 and ok2
        endif
        if not ok
            skipped$ = skipped$ + newline$ + "  " + base$ + " (target or word tier missing, or not an interval tier)"
        else
            snd = Read from file: input_folder$ + file$
            nch = Get number of channels
            if nch > 1
                mono = Extract one channel: 1
                removeObject: snd
                snd = mono
            endif
            selectObject: snd
            sample = Get sampling period
            snd_dur = Get total duration
            selectObject: tg
            tg_dur = Get total duration
            # a TextGrid that belongs to this sound is as long as the sound; if not, the labels would point at
            # the wrong places, so nothing is measured
            mismatch = abs (snd_dur - tg_dur) > 0.05
            if mismatch
                mism$ = mism$ + newline$ + "  " + base$ + ": sound " + fixed$ (snd_dur, 3) + " s, TextGrid " + fixed$ (tg_dur, 3) + " s"
            endif
            selectObject: tg
            nint = Get number of intervals: target_tier
            for j to nint
                selectObject: tg
                lab$ = Get label of interval: target_tier, j
                lab$ = replace_regex$ (lab$, "^[ \t]+|[ \t]+$", "", 0)
                if lab$ = target_label$
                    t1 = Get start time of interval: target_tier, j
                    t2 = Get end time of interval: target_tier, j
                    w = Get interval at time: word_tier, (t1 + t2) / 2
                    word$ = ""
                    if w > 0
                        word$ = Get label of interval: word_tier, w
                        w1 = Get start time of interval: word_tier, w
                        w2 = Get end time of interval: word_tier, w
                    endif
                    @measure
                endif
            endfor
            removeObject: snd
        endif
        removeObject: tg
    endif
endfor
removeObject: list
Text writing preferences: "try ISO Latin-1, then UTF-16"

writeInfoLine: nrows, " interval(s) labelled """, target_label$, """ from ", nfiles, " sound file(s) -> ", output_file$
appendInfoLine: "Settings: pitch ", pitch_floor, "-", pitch_ceiling, " Hz; silence threshold ", silence_threshold, "; voicing threshold ", voicing_threshold
if nna > 0
    appendInfoLine: nna, " of them could not be measured (NA); see the column 'note'."
endif
if mism$ <> ""
    appendInfoLine: "WARNING: sound and TextGrid have different durations, so they may not belong together. Not measured (NA):", mism$
endif
if skipped$ <> ""
    appendInfoLine: "Skipped:", skipped$
endif


# the peak as Praat's pitch analysis computes it: largest absolute sample after subtracting the mean
procedure peak: .t1, .t2
    selectObject: snd
    .part = Extract part: .t1, .t2, "rectangular", 1, "no"
    Subtract mean
    .value = Get absolute extremum: 0, 0, "None"
    removeObject: .part
endproc

# Number of locally unvoiced frames of a Pitch object: the same count as in the Voice report. A frame is
# voiced if its intensity (level relative to the peak of the analysed sound) is at least the silence
# threshold and its strongest candidate between the pitch floor and ceiling is at least the voicing threshold.
# Praat has no query for these values, so the Pitch object is written to a small temporary text file in the
# output folder and read back.
procedure unvoicedFrames: .pitch, .silence
    selectObject: .pitch
    .tmp$ = output_folder$ + "voicing_temporary_file.Pitch"
    Save as text file: .tmp$
    .lines = Read Strings from raw text file: .tmp$
    deleteFile: .tmp$
    .nlines = Get number of strings
    .n = 0
    .count = 0
    .intensity = undefined
    .best = 0
    .freq = undefined
    for .i to .nlines
        .line$ = Get string: .i
        if index (.line$, "intensity = ") > 0
            # a new frame starts: first judge the one before it
            @judgeFrame
            .intensity = extractNumber (.line$, "intensity = ")
            .best = 0
        elsif index (.line$, "frequency = ") > 0
            .freq = extractNumber (.line$, "frequency = ")
        elsif index (.line$, "strength = ") > 0
            .strength = extractNumber (.line$, "strength = ")
            if .freq > pitch_floor and .freq < pitch_ceiling and .strength > .best
                .best = .strength
            endif
        endif
    endfor
    @judgeFrame
    removeObject: .lines
endproc

procedure judgeFrame
    if unvoicedFrames.intensity <> undefined
        unvoicedFrames.n += 1
        if unvoicedFrames.intensity < unvoicedFrames.silence or unvoicedFrames.best < voicing_threshold
            unvoicedFrames.count += 1
        endif
    endif
endproc

procedure measure
    voiced$ = "NA"
    unvoiced$ = "NA"
    nframes$ = "NA"
    note$ = ""
    ratio$ = "NA"
    thr$ = "NA"
    if mismatch
        note$ = "sound and TextGrid have different durations"
    # one sample of margin: the cut-out part can be up to a sample shorter than the interval
    elsif t2 - t1 < min_dur + sample
        note$ = "shorter than " + fixed$ (min_dur * 1000, 1) + " ms"
    elsif replace_regex$ (word$, "[ \t]+", "", 0) = ""
        note$ = "no labelled word around this interval"
    else
        @peak: t1, t2
        own_peak = peak.value
        if own_peak = 0 or own_peak = undefined
            # digital silence
            voiced$ = "0.00"
            unvoiced$ = "100.00"
            note$ = "digital silence"
        else
            threshold = silence_threshold
            @peak: w1, w2
            threshold = silence_threshold * peak.value / own_peak
            ratio$ = fixed$ (peak.value / own_peak, 3)
            thr$ = fixed$ (threshold, 4)
            selectObject: snd
            part = Extract part: t1, t2, "rectangular", 1, "no"
            # if Praat refuses the interval (e.g. "shorter than window length"), give NA instead of stopping
            nocheck To Pitch (cc): 0, pitch_floor, 15, "no", silence_threshold, voicing_threshold, 0.01, 0.35, 0.14, pitch_ceiling
            if numberOfSelected ("Pitch") = 0
                note$ = "Praat: too short for the pitch analysis"
                removeObject: part
            else
                pitch = selected ("Pitch")
                @unvoicedFrames: pitch, threshold
                nframes$ = string$ (unvoicedFrames.n)
                unvoiced = 100 * unvoicedFrames.count / unvoicedFrames.n
                removeObject: part, pitch
                if threshold > 1
                    note$ = "below the silence threshold (relative to the word's peak) throughout"
                endif
                voiced$ = fixed$ (100 - unvoiced, 2)
                unvoiced$ = fixed$ (unvoiced, 2)
            endif
        endif
    endif
    if voiced$ = "NA"
        nna += 1
    endif
    nrows += 1
    # text in double quotes, so that a comma in a label cannot break the CSV
    q$ = """"
    f$ = q$ + replace$ (base$, q$, q$ + q$, 0) + q$
    wd$ = q$ + replace$ (word$, q$, q$ + q$, 0) + q$
    lb$ = q$ + replace$ (lab$, q$, q$ + q$, 0) + q$
    row$ = f$ + "," + wd$ + "," + lb$ + "," + fixed$ (t1 * 1000, 2) + "," + fixed$ (t2 * 1000, 2) + "," + fixed$ ((t2 - t1) * 1000, 2) + "," + nframes$
    row$ = row$ + "," + ratio$ + "," + thr$
    appendFileLine: output_file$, row$ + "," + voiced$ + "," + unvoiced$ + "," + q$ + note$ + q$ + "," + string$ (pitch_floor) + "," + string$ (pitch_ceiling) + "," + string$ (silence_threshold) + "," + string$ (voicing_threshold)
endproc
