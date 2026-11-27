from distutils import sysconfig
import os
from setuptools import setup, Extension
from setuptools.command.build_ext import build_ext
import shutil
from sys import platform

package_name = "DSCSTools"
boost_inc_dir = os.environ["BOOST_INC_DIR"]
boost_lib_dir = os.environ["BOOST_LIB_DIR"]

include_dirs = [boost_inc_dir]
library_dirs = [boost_lib_dir]

pysobj_suffix = "so"
libraries = ["boost_filesystem"]
extra_objects = []
extra_link_args = []

BUILD_ARGS = {}
for compiler, args in [
        ('gcc', ['-std=c++14', '-fpermissive']),
        ('g++', ['-std=c++14', '-fpermissive']),
        ('clang', ['-std=c++14', '-fpermissive']),
        ('clang++', ['-std=c++14', '-fpermissive']),
        ('unix', ['-std=c++14', '-fpermissive'])]:
    BUILD_ARGS[compiler] = args

def get_ext_filename_without_platform_suffix(filename):
    name, ext = os.path.splitext(filename)
    ext_suffix = sysconfig.get_config_var('EXT_SUFFIX')
    if ext_suffix == ext:
        return filename
    ext_suffix = ext_suffix.replace(ext, '')
    idx = name.find(ext_suffix)
    if idx == -1:
        return filename
    else:
        return name[:idx] + ext

class CustomBuildExt(build_ext):
    def build_extensions(self):
        compiler = self.compiler.compiler_type
        args = BUILD_ARGS.get(compiler, ['-std=c++14', '-fpermissive'])
        for ext in self.extensions:
            ext.extra_compile_args = args
        build_ext.build_extensions(self)
    def get_ext_filename(self, ext_name):
        filename = super().get_ext_filename(ext_name)
        return get_ext_filename_without_platform_suffix(filename)

setup(
    name=package_name,
    cmdclass={ 'build_ext': CustomBuildExt },
    ext_modules = [Extension(
       package_name,
       sources=[
           "DSCSTools.pyx",
           os.path.join("py", "python.cpp"),
           os.path.join("DSCSTools", "libs", "doboz", "Compressor.cpp"),
           os.path.join("DSCSTools", "libs", "doboz", "Decompressor.cpp"),
           os.path.join("DSCSTools", "libs", "doboz", "Dictionary.cpp"),
           os.path.join("DSCSTools", "DSCSTools", "AFS2.cpp"),
           os.path.join("DSCSTools", "DSCSTools", "EXPA.cpp"),
           os.path.join("DSCSTools", "DSCSTools", "MDB1.cpp"),
           os.path.join("DSCSTools", "DSCSTools", "SaveFile.cpp")
       ],
       language="c++",
       include_dirs=[*include_dirs],
       library_dirs=[*library_dirs],
       libraries=[*libraries],
       extra_objects=[*extra_objects],
       extra_link_args=[*extra_link_args]
   )]
)

os.makedirs("dist", exist_ok=True)
compiled_sobj = os.extsep.join((package_name, pysobj_suffix))
dest_path = os.path.join("dist", compiled_sobj)
if os.path.exists(dest_path):
    os.remove(dest_path)
shutil.copy2(compiled_sobj, dest_path)
