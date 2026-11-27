import os
import subprocess


class VGAudioHandler:
    def __init__(self, script_loc):
        # Match the shipped filename's case; it matters off Windows
        self.exe_path = os.path.join(script_loc, "libs", "vgaudio", "VGAudioCli.exe")
        # .NET Framework exe: needs Mono to run outside Windows
        self.cmd = [self.exe_path] if os.name == "nt" else ["mono", self.exe_path]
    
    def HCA_to_WAV(self, input_path, output_path):
        subprocess.run([*self.cmd, 
                        "-i", input_path, 
                        "-o", output_path,
                        "--out-format", "wav",
                        "--keycode", "2897314143465725881"])
        
    def HCAs_to_WAVs(self, input_path, output_path):
        print(" ".join([*self.cmd,
                        "-b",
                        "-i", input_path, 
                        "-o", output_path,
                        "--out-format", "wav",
                        "--keycode", "2897314143465725881"]))
        subprocess.run([*self.cmd,
                        "-b",
                        "-i", input_path, 
                        "-o", output_path,
                        "--out-format", "wav",
                        "--keycode", "2897314143465725881"])
    
    def WAV_to_HCA(self, input_path, output_path):
        subprocess.run([*self.cmd, 
                        "-i", input_path, 
                        "-o", output_path,
                        "--out-format", "hca",
                        "--keycode", "2897314143465725881"])
        
    def WAVs_to_HCAs(self, input_path, output_path):
        subprocess.run([*self.cmd, 
                        "-b",
                        "-i", input_path, 
                        "-o", output_path,
                        "--out-format", "hca",
                        "--keycode", "2897314143465725881"])
    
    def WAV_to_HCA_looped(self, input_path, output_path, start_sample, end_sample):
        subprocess.run([*self.cmd, 
                        "-i", input_path, 
                        "-o", output_path,
                        "-l", f"{start_sample}-{end_sample}",
                        "--out-format", "hca",
                        "--keycode", "2897314143465725881"])
