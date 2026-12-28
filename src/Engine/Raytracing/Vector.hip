#pragma once
#include "hip/hip_runtime.h"
#include "Constants.hip"
#include <math.h>
#include <random>

#ifndef __HIPCC__
#define __host__
#define __device__
#endif

// Generic Triplet type for storing things like colors to differentiate from vectors
struct Triplet {
    float x{0}, y{0}, z{0};

    __host__ __device__ Triplet() = default;
    __host__ __device__ Triplet(float x, float y, float z) : x(x), y(y), z(z) {}
    __host__ __device__ Triplet(float x) : x(x), y(x), z(x) {}

    __device__ static inline Triplet Random(hiprandState *dCurandState) {
        float x = hiprand_uniform(dCurandState);
        float y = hiprand_uniform(dCurandState);
        float z = hiprand_uniform(dCurandState);

        float theta = acosf(sqrtf(x));
        float phi = 2 * Constants::pi * sin(y);

        return Triplet(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi));
    }

    __device__ static inline Triplet Random(float min, float max, hiprandState *dCurandState) {
        float x = hiprand_uniform(dCurandState) * (max - min) + min;
        float y = hiprand_uniform(dCurandState) * (max - min) + min;
        float z = hiprand_uniform(dCurandState) * (max - min) + min;

        float theta = acosf(sqrtf(x));
        float phi = 2 * Constants::pi * sin(y);

        return Triplet(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi));
        // return Triplet(x, y, z);
    }

    __host__ __device__ inline bool NearZero() const {
        constexpr float s = 1e-8;
        return (fabs(x) < s) && (fabs(y) < s) && (fabs(z) < s);
    }

    // Operator overloads
    // +
    __host__ __device__ inline Triplet operator+(const Triplet &otherTriplet) const {
        return Triplet(x + otherTriplet.x, y + otherTriplet.y, z + otherTriplet.z);
    }

    __host__ __device__ inline Triplet &operator+=(const Triplet &otherTriplet) {
        x += otherTriplet.x;
        y += otherTriplet.y;
        z += otherTriplet.z;
        return *this;
    }

    // -
    __host__ __device__ inline Triplet operator-(const Triplet &otherTriplet) const {
        return Triplet(x - otherTriplet.x, y - otherTriplet.y, z - otherTriplet.z);
    }

    __host__ __device__ inline Triplet operator-() const {
        return Triplet(-x, -y, -z);
    }

    __host__ __device__ inline Triplet &operator-=(const Triplet &otherTriplet) {
        x -= otherTriplet.x;
        y -= otherTriplet.y;
        z -= otherTriplet.z;
        return *this;
    }


    // *
    __host__ __device__ inline Triplet operator*(const Triplet &otherTriplet) const {
        return Triplet(x * otherTriplet.x, y * otherTriplet.y, z * otherTriplet.z);
    }

    __host__ __device__ inline Triplet operator*=(const Triplet &otherTriplet) {
        x *= otherTriplet.x;
        y *= otherTriplet.y;
        z *= otherTriplet.z;

        return *this;
    }

    __host__ __device__ inline Triplet operator*(float t) const {
        return Triplet(x * t, y * t, z * t);
    }

    __host__ __device__ friend inline Triplet operator*(float t, const Triplet &v) {
        return Triplet(v.x * t, v.y * t, v.z * t);
    }

    // /
    __host__ __device__ inline Triplet operator/(float t) const {
        return Triplet(x / t, y / t, z / t);
    }
};

struct Vector3 : Triplet {
    __host__ __device__ inline Vector3() : Triplet(0, 0, 0) {}

    __host__ __device__ inline Vector3(float x, float y, float z) : Triplet(x, y, z) {}

    __host__ __device__ inline Vector3(const Triplet &t) : Triplet(t.x, t.y, t.z) {}

    __host__ __device__ inline float Length() const {
        return sqrt(LengthSquared());
    }

    __host__ __device__ inline float LengthSquared() const {
        return x * x + y * y + z * z;
    }

    __device__ static inline Vector3 RandomInUnitSphere(hiprandState *dCurandState) {
        while (true) {
            Vector3 p = Vector3::Random(-1, 1, dCurandState);
            if (p.LengthSquared() < 1) {
                return p;
            }
        }
    }

    __device__ static inline Vector3 RandomUnitVector(hiprandState *dCurandState) {
        return UnitVector(RandomInUnitSphere(dCurandState));
    }

    __device__ static inline Vector3 RandomOnHmisphere(const Vector3 &normal, hiprandState *dCurandState) {
        Vector3 onUnitSphere = RandomUnitVector(dCurandState);
        if (Dot(onUnitSphere, normal) > 0.0) {
            return onUnitSphere;
        } else {
            return -onUnitSphere;
        }
    }

    __host__ __device__ static inline Vector3 Reflect(const Vector3 &v, const Vector3 &n) {
        return v - 2 * Dot(v, n) * n;
    }

    __host__ __device__ static inline Vector3 Refract(const Vector3 &v, const Vector3 &n, float refractionRatio) {
        // Need to calculate refracted ray direction, but can only calculate snells law for 
        // angles (on one plane)
        float cosTheta = fminf(Vector3::Dot(-v, n), 1.0f);
        Vector3 normalScaled = n * cosTheta;
        Vector3 perp = refractionRatio * (v + normalScaled);
        Vector3 par = -sqrt(1.0f - perp.LengthSquared()) * n;

        return perp + par;
    }

    __host__ __device__ static inline float Dot(const Vector3 &vector1, const Vector3 &vector2) {
        return vector1.x * vector2.x + vector1.y * vector2.y + vector1.z * vector2.z;
    }

    __host__ __device__ static inline Vector3 Cross(const Vector3 &vector1, const Vector3 &vector2) {
        return Vector3((vector1.y * vector2.z) - (vector1.z * vector2.y),
                       (vector1.z * vector2.x) - (vector1.x * vector2.z),
                       (vector1.x * vector2.y) - (vector1.y * vector2.x));
    }

    __host__ __device__ static inline Vector3 UnitVector(const Vector3 &vector) {
        return vector / vector.Length();
    }

    // Operator overloads
    // +
    __host__ __device__ inline Vector3 operator+(Vector3 otherVector) const {
        return Vector3(x + otherVector.x, y + otherVector.y, z + otherVector.z);
    }

    // -
    __host__ __device__ inline Vector3 operator-(Vector3 otherVector) const {
        return Vector3(x - otherVector.x, y - otherVector.y, z - otherVector.z);
    }

    __host__ __device__ inline Vector3 operator-() const {
        return Vector3(-x, -y, -z);
    }

    // *
    __host__ __device__ inline Vector3 operator*(Vector3 otherVector) const {
        return Vector3(x * otherVector.x, y * otherVector.y, z * otherVector.z);
    }

    __host__ __device__ inline Vector3 operator*(float t) const {
        return Vector3(x * t, y * t, z * t);
    }

    __host__ __device__ friend inline Vector3 operator*(float t, const Vector3 &v) {
        return Vector3(v.x * t, v.y * t, v.z * t);
    }

    // /
    __host__ __device__ inline Vector3 operator/(float t) const {
        return Vector3(x / t, y / t, z / t);
    }
};

struct Frame {
    Vector3 t, b, n;

    __device__ Frame(const Vector3& normal): n(normal) {
        float sign = copysignf(1.0, n.z);
        float a = -1.0f / (sign + n.z);
        float c = n.x * n.y * a;

        t = Vector3(1 + sign * n.x * n.x * a, sign * c, -sign * n.x);
        b = Vector3(c, sign + n.y * n.y * a, -n.y);
    }

    __device__ Vector3 ToLocal(const Vector3 &v) const {
        return Vector3(Vector3::Dot(v, t), Vector3::Dot(v, b), Vector3::Dot(v, n));
    }

    __device__ Vector3 ToWorld(const Vector3 &v) const {
        return v.x * t + v.y * b + v.z * n;
    }
};
